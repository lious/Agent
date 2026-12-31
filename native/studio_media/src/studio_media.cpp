#include "studio_media.h"
extern "C" {
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/imgutils.h>
#include <libavutil/pixdesc.h>
#include <libswresample/swresample.h>
#include <libswscale/swscale.h>
}
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <functional>
#include <limits>
#include <map>
#include <memory>
#include <mutex>
#include <nlohmann/json.hpp>
#include <set>
#include <stdexcept>
#include <string>
#include <unistd.h>
#include <vector>
#include <utility>
// Design 3.10 / user t552u: spatial frame edge matches schema canvas max.
static constexpr int kMaxFrameEdge = 8192;
static constexpr int64_t kMaxFramePixels = 8192LL * 8192;
// Our ENCODER_LEVEL_LIMIT gate (not an FFmpeg hard fail): cover kMaxFrameEdge^2.
static constexpr int64_t kMaxEncoderMacroblocks = (8192 / 16) * (8192 / 16); // 262144
static constexpr int64_t kMaxEncoderMacroblockRate = kMaxEncoderMacroblocks * 120; // vs FRAME_RATE_LIMIT

using J = nlohmann::json;
#include <sys/stat.h>
#ifdef STUDIO_ENABLE_PULSE
#include <pulse/pulseaudio.h>
#endif
#include <array>
#include <chrono>
#include <thread>
namespace {
// Counts application-owned AVFrame headers, not opaque codec/GPU internals.
std::atomic<uint64_t> live_owned_frames{0};
AVFrame *owned_frame_alloc(){auto *f=av_frame_alloc();if(f)++live_owned_frames;return f;}
void owned_frame_free(AVFrame **f){if(f && *f){av_frame_free(f);--live_owned_frames;}}
struct Error : std::runtime_error {
  using std::runtime_error::runtime_error;
};
void ok(int result) {
  if (result < 0) {
    char message[AV_ERROR_MAX_STRING_SIZE];
    av_strerror(result, message, sizeof(message));
    throw Error(std::string("FFMPEG_ERROR:") + message);
  }
}
char *encode(const J &j) {
  const auto s = j.dump();
  auto *b = static_cast<char *>(std::malloc(s.size() + 1));
  if (!b)
    return nullptr;
  std::memcpy(b, s.c_str(), s.size() + 1);
  return b;
}
template <class F> char *boundary(F action) {
  try {
    return encode(J{{"ok", true}, {"value", action()}});
  } catch (const std::exception &e) {
    return encode(J{{"ok", false}, {"code", e.what()}});
  } catch (...) {
    return encode(J{{"ok", false}, {"code", "NATIVE_EXCEPTION"}});
  }
}
#ifdef STUDIO_ENABLE_PULSE
#include "pulse_playback.inc"
constexpr bool pulse_enabled = true;
#else
constexpr bool pulse_enabled = false;
#endif
struct Engine {
  std::string ns;
  std::mutex busy;
#ifdef STUDIO_ENABLE_PULSE
  std::mutex playback_mutex;
  bool playback_closed = false;
  std::unique_ptr<PulsePlayback> playback;
  uint64_t playback_epoch = 0;
#endif
  std::atomic<uint64_t> epoch{0};
  std::atomic<uint64_t> encoded_audio_samples{0};
  std::atomic<uint64_t> rendered_video_frames{0};
  explicit Engine(std::string n) : ns(std::move(n)) {}
};
std::mutex registry_lock;
std::map<uint64_t, std::shared_ptr<Engine>> engines;
uint64_t next_handle = 1;
std::shared_ptr<Engine> engine(uint64_t id, const char *ns) {
  std::lock_guard guard(registry_lock);
  auto it = engines.find(id);
  if (it == engines.end())
    throw Error("INVALID_HANDLE");
  if (!ns || it->second->ns != ns)
    throw Error("NAMESPACE_MISMATCH");
  return it->second;
}
void local_file(const std::string &path) {
  auto p = std::filesystem::path(path);
  if (!p.is_absolute() || !std::filesystem::is_regular_file(p) ||
      std::filesystem::is_symlink(p))
    throw Error("LOCAL_FILE_REQUIRED");
}
struct Input {
  AVFormatContext *format = nullptr;
  AVCodecContext *decoder = nullptr;
  AVPacket *packet = nullptr;
  AVFrame *current = nullptr;
  AVFrame *next = nullptr;
  int video = -1;
  bool drained = false;
  int packets = 0;
  std::function<void()> check = [] {};
  Input() = default;
  Input(const Input &) = delete;
  Input &operator=(const Input &) = delete;
  ~Input() {
    owned_frame_free(&current);
    owned_frame_free(&next);
    av_packet_free(&packet);
    avcodec_free_context(&decoder);
    avformat_close_input(&format);
  }
  void open(const std::string &path) {
    local_file(path);
    AVDictionary *options = nullptr;
    av_dict_set(&options, "protocol_whitelist", "file", 0);
    // png_pipe/image2/jpeg_pipe: still image Asset clips (S1). Video containers unchanged.
    av_dict_set(&options, "format_whitelist",
                "mov,matroska,webm,avi,wav,mp3,flac,ogg,image2,png_pipe,jpeg_pipe,mjpeg,gif,webp_pipe,apng", 0);
    av_dict_set(&options, "enable_drefs", "0", 0);
    av_dict_set(&options, "use_absolute_path", "0", 0);
    const int ret = avformat_open_input(&format, ("file:" + path).c_str(),
                                        nullptr, &options);
    av_dict_free(&options);
    ok(ret);
    ok(avformat_find_stream_info(format, nullptr));
    if (format->nb_streams > 64)
      throw Error("STREAM_LIMIT");
    video = av_find_best_stream(format, AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
  }
  void prepare() {
    if (video < 0)
      throw Error("VIDEO_STREAM_REQUIRED");
    auto *st = format->streams[video];
    if (st->codecpar->width < 2 || st->codecpar->height < 2 ||
        st->codecpar->width > kMaxFrameEdge || st->codecpar->height > kMaxFrameEdge)
      throw Error("FRAME_SIZE_LIMIT");
    const auto *codec = avcodec_find_decoder(st->codecpar->codec_id);
    if (!codec)
      throw Error("DECODER_UNAVAILABLE");
    decoder = avcodec_alloc_context3(codec);
    if (!decoder)
      throw Error("OUT_OF_MEMORY");
    ok(avcodec_parameters_to_context(decoder, st->codecpar));
    decoder->max_pixels = kMaxFramePixels;
    decoder->thread_count = 2;
    ok(avcodec_open2(decoder, codec, nullptr));
    packet = av_packet_alloc();
    if (!packet)
      throw Error("OUT_OF_MEMORY");
  }
  AVFrame *decode() {
    auto *frame = owned_frame_alloc();
    if (!frame)
      throw Error("OUT_OF_MEMORY");
    try {
      for (;;) {
        check();
        const int r = avcodec_receive_frame(decoder, frame);
        if (r == 0)
          return frame;
        if (r == AVERROR_EOF) {
          owned_frame_free(&frame);
          return nullptr;
        }
        if (r != AVERROR(EAGAIN))
          ok(r);
        if (drained)
          throw Error("DECODE_DRAIN_PROTOCOL");
        bool fed = false;
        while (!fed) {
          check();
          if (++packets > 2000000)
            throw Error("PACKET_LIMIT");
          const int result = av_read_frame(format, packet);
          if (result == AVERROR_EOF) {
            ok(avcodec_send_packet(decoder, nullptr));
            drained = true;
            fed = true;
          } else {
            ok(result);
            if (packet->stream_index == video) {
              const int sent = avcodec_send_packet(decoder, packet);
              av_packet_unref(packet);
              ok(sent);
              fed = true;
            } else
              av_packet_unref(packet);
          }
        }
      }
    } catch (...) {
      owned_frame_free(&frame);
      throw;
    }
  }
  int64_t pts(const AVFrame *frame) const {
    if (frame->best_effort_timestamp == AV_NOPTS_VALUE)
      throw Error("MISSING_PTS");
    return frame->best_effort_timestamp;
  }
  AVFrame *at(int64_t target) {
    if (!current) {
      current = decode();
      if (!current)
        throw Error("EMPTY_VIDEO");
      if (format->streams[video]->start_time == AV_NOPTS_VALUE ||
          pts(current) != format->streams[video]->start_time)
        throw Error("START_PTS_POLICY_REQUIRED");
      next = decode();
    }
    if (pts(current) > target)
      throw Error("SOURCE_BEFORE_FIRST_FRAME");
    while (next && pts(next) <= target) {
      if (pts(next) <= pts(current))
        throw Error("NON_MONOTONIC_PTS");
      owned_frame_free(&current);
      current = std::exchange(next,nullptr);
      next = decode();
    }
    if (!next) {
      auto duration = current->duration;
      if (duration <= 0) {
        auto fps = av_guess_frame_rate(format, format->streams[video], nullptr);
        if (fps.num > 0 && fps.den > 0)
          duration =
              av_rescale_q(1, av_inv_q(fps), format->streams[video]->time_base);
      }
      if (duration <= 0 ||
          static_cast<__int128>(target) - pts(current) >= duration)
        throw Error("SOURCE_AFTER_LAST_FRAME");
    }
    return current;
  }
};
int64_t integer(const J &v, const char *field, int64_t min, int64_t max) {
  if (!v.contains(field) || !v[field].is_number_integer())
    throw Error("RECIPE_TYPE");
  const auto n = v[field].get<int64_t>();
  if (n < min || n > max)
    throw Error("RECIPE_RANGE");
  return n;
}
void keys(const J &v, std::initializer_list<const char *> names) {
  if (!v.is_object() || v.size() != names.size())
    throw Error("RECIPE_FIELDS");
  for (auto n : names)
    if (!v.contains(n))
      throw Error("RECIPE_FIELDS");
}
J parse_recipe(const char *text) {
  std::vector<std::set<std::string>> objects;
  return J::parse(text, [&](int depth, J::parse_event_t event, J &value) {
    if (depth > 64)
      throw Error("RECIPE_DEPTH_LIMIT");
    if (event == J::parse_event_t::object_start)
      objects.emplace_back();
    if (event == J::parse_event_t::key &&
        !objects.back().insert(value.get<std::string>()).second)
      throw Error("RECIPE_DUPLICATE_KEY");
    if (event == J::parse_event_t::object_end)
      objects.pop_back();
    return true;
  });
}
bool still_image_format(const AVFormatContext *format);
J probe(Input &in) {
  J streams = J::array();
  for (unsigned i = 0; i < in.format->nb_streams; i++) {
    auto *st = in.format->streams[i];
    auto *p = st->codecpar;
    if (p->codec_type != AVMEDIA_TYPE_VIDEO &&
        p->codec_type != AVMEDIA_TYPE_AUDIO)
      continue;
    const auto fps = av_guess_frame_rate(in.format, st, nullptr);
    int64_t ticks = st->duration;
    AVRational duration_tb = st->time_base;
    if (ticks == AV_NOPTS_VALUE || st->start_time == AV_NOPTS_VALUE)
      throw Error("STREAM_TIMESTAMP_METADATA_UNAVAILABLE");
    if (ticks == AV_NOPTS_VALUE || ticks <= 0 || st->time_base.num <= 0 ||
        st->time_base.den <= 0)
      throw Error("DURATION_UNAVAILABLE");
    const auto *desc =
        av_pix_fmt_desc_get(static_cast<AVPixelFormat>(p->format));
    const auto *profile = avcodec_profile_name(p->codec_id, p->profile);
    char layout[256] = {};
    if (p->codec_type == AVMEDIA_TYPE_AUDIO &&
        av_channel_layout_describe(&p->ch_layout, layout, sizeof(layout)) < 0)
      throw Error("CHANNEL_LAYOUT_UNAVAILABLE");
    streams.push_back(J{
        {"index", i},
        {"type", p->codec_type == AVMEDIA_TYPE_VIDEO ? "video" : "audio"},
        {"codec", avcodec_get_name(p->codec_id)},
        {"profile", profile ? J(profile) : J(nullptr)},
        {"level", p->level},
        {"channelLayout",
         p->codec_type == AVMEDIA_TYPE_AUDIO ? J(layout) : J(nullptr)},
        {"width", p->width},
        {"height", p->height},
        {"pixelFormat",
         p->codec_type == AVMEDIA_TYPE_VIDEO &&
                 av_get_pix_fmt_name(static_cast<AVPixelFormat>(p->format))
             ? av_get_pix_fmt_name(static_cast<AVPixelFormat>(p->format))
             : "unknown"},
        {"timeBase", {{"n", st->time_base.num}, {"d", st->time_base.den}}},
        {"startPTS",
         std::to_string(st->start_time == AV_NOPTS_VALUE ? 0 : st->start_time)},
        {"durationTicks", std::to_string(ticks)},
        {"durationTimeBase", {{"n", duration_tb.num}, {"d", duration_tb.den}}},
        {"fps", {{"n", fps.num}, {"d", fps.den}}},
        {"sampleRate", p->sample_rate},
        {"channels", p->ch_layout.nb_channels},
        {"primaries", av_color_primaries_name(p->color_primaries)
                          ? av_color_primaries_name(p->color_primaries)
                          : "unspecified"},
        {"transfer", av_color_transfer_name(p->color_trc)
                         ? av_color_transfer_name(p->color_trc)
                         : "unspecified"},
        {"matrix", av_color_space_name(p->color_space)
                       ? av_color_space_name(p->color_space)
                       : "unspecified"},
        {"range", p->color_range == AVCOL_RANGE_JPEG
                      ? "full"
                      : (p->color_range == AVCOL_RANGE_MPEG ? "limited"
                                                            : "unspecified")},
        {"bitDepth", desc ? desc->comp[0].depth : 8},
        {"hasAlpha",
         desc == nullptr || (desc->flags & AV_PIX_FMT_FLAG_ALPHA) != 0},
        {"rotation",
         av_packet_side_data_get(p->coded_side_data, p->nb_coded_side_data,
                                 AV_PKT_DATA_DISPLAYMATRIX) != nullptr}});
  }
  if (in.video >= 0) {
    in.prepare();
    // Still image Asset: static 1x domain — one decoded frame, no PTS crawl.
    if (still_image_format(in.format)) {
      auto *st = in.format->streams[in.video];
      if (st->start_time == AV_NOPTS_VALUE)
        st->start_time = 0;
      auto *frame = in.decode();
      if (!frame)
        throw Error("EMPTY_VIDEO");
      owned_frame_free(&frame);
      for (auto &stream : streams) {
        if (stream["type"] == "video" &&
            stream["index"].get<int>() == in.video)
          stream["variableFrameRate"] = false;
      }
    } else {
      int64_t previous = AV_NOPTS_VALUE, delta = 0;
      bool variable = false;
      int frames = 0;
      while (auto *frame = in.decode()) {
        const auto timestamp = in.pts(frame);
        owned_frame_free(&frame);
        if (frames == 0 && timestamp != in.format->streams[in.video]->start_time)
          throw Error("START_PTS_POLICY_REQUIRED");
        if (++frames > 120000)
          throw Error("PROBE_FRAME_LIMIT");
        if (previous != AV_NOPTS_VALUE) {
          const auto interval = timestamp - previous;
          if (interval <= 0)
            throw Error("NON_MONOTONIC_PTS");
          if (delta != 0 && interval != delta)
            variable = true;
          delta = interval;
        }
        previous = timestamp;
      }
      for (auto &stream : streams) {
        stream["variableFrameRate"] =
            stream["type"] == "video" ? (stream["index"].get<int>() != in.video ||
                                         variable || frames < 2)
                                      : false;
      }
    }
  }
  return J{{"streams", streams}, {"videoIndex", in.video}};
}
#include "audio_io.inc"
// Exact Schema transform2d fields; bounded CPU profile, never arbitrary filters.
struct Transform2d {
  double tx=0,ty=0,sx=1,sy=1,deg=0,ax=.5,ay=.5;
  double left=0,top=0,right=1,bottom=1,exposure=0,contrast=1,saturation=1;
  bool matrix_identity() const {return tx==0 && ty==0 && sx==1 && sy==1 && std::fmod(deg,360.0)==0;}
  bool raster_identity() const {return left==0 && top==0 && right==1 && bottom==1 && exposure==0 && contrast==1 && saturation==1;}
  bool identity() const {return matrix_identity() && raster_identity();}
};
void fill_transform_matrix(Transform2d &t, const J &p) {
  keys(p,{"translateX","translateY","scaleX","scaleY","rotationDeg","anchorX","anchorY"});
  if(p.size()!=7)throw Error("TRANSFORM_PARAMETERS_UNSUPPORTED");
  auto number=[&](const char *k){if(!p[k].is_number())throw Error("TRANSFORM_PARAMETERS_UNSUPPORTED");double v=p[k].get<double>();if(!std::isfinite(v))throw Error("TRANSFORM_PARAMETERS_UNSUPPORTED");return v;};
  t.tx=number("translateX");t.ty=number("translateY");t.sx=number("scaleX");t.sy=number("scaleY");t.deg=number("rotationDeg");t.ax=number("anchorX");t.ay=number("anchorY");
  if(t.sx<=0 || t.sy<=0 || t.sx>100 || t.sy>100)throw Error("TRANSFORM_SCALE_RANGE");
  if(t.ax<0 || t.ax>1 || t.ay<0 || t.ay>1)throw Error("TRANSFORM_ANCHOR_RANGE");
  if(std::abs(t.tx)>1000000 || std::abs(t.ty)>1000000 || std::abs(t.deg)>1000000 || t.sx<.000001 || t.sy<.000001)throw Error("TRANSFORM_CPU_PROFILE_RANGE");
}
void fill_raster_effects(Transform2d &t, const J &r) {
  if(!r.is_object() || r.empty() || r.size()>2)throw Error("RASTER_PARAMETERS_UNSUPPORTED");
  for(auto it=r.begin();it!=r.end();++it)if(it.key()!="crop" && it.key()!="colorBasic")throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  auto number=[](const J &p,const char *k){if(!p[k].is_number())throw Error("RASTER_PARAMETERS_UNSUPPORTED");const double v=p[k].get<double>();if(!std::isfinite(v))throw Error("RASTER_PARAMETERS_UNSUPPORTED");return v;};
  if(r.contains("crop")){const auto &p=r["crop"];keys(p,{"left","top","right","bottom"});t.left=number(p,"left");t.top=number(p,"top");t.right=number(p,"right");t.bottom=number(p,"bottom");if(t.left<0||t.top<0||t.right>1||t.bottom>1||t.left>=t.right||t.top>=t.bottom)throw Error("CROP_RANGE");}
  if(r.contains("colorBasic")){const auto &p=r["colorBasic"];keys(p,{"exposureStops","contrast","saturation"});t.exposure=number(p,"exposureStops");t.contrast=number(p,"contrast");t.saturation=number(p,"saturation");if(t.exposure < -8 || t.exposure>8 || t.contrast<0 || t.contrast>2 || t.saturation<0 || t.saturation>2)throw Error("COLOR_BASIC_RANGE");}
}
// Dart compiles hold/linear schedules; native never interpolates a second copy.
std::vector<Transform2d> build_frame_transforms(const J &recipe, int64_t length, const Transform2d &base) {
  const bool has_tf = recipe.contains("transformFrames");
  const bool has_rf = recipe.contains("rasterEffectsFrames");
  if(!has_tf && !has_rf) return {};
  if(has_tf) {
    if(recipe.contains("transform2d")) throw Error("TRANSFORM_SCHEDULE_RANGE");
    const auto &values=recipe["transformFrames"];
    if(!values.is_array() || values.size()!=static_cast<size_t>(length)) throw Error("TRANSFORM_SCHEDULE_RANGE");
  }
  if(has_rf) {
    if(recipe.contains("rasterEffects")) throw Error("RASTER_SCHEDULE_RANGE");
    const auto &values=recipe["rasterEffectsFrames"];
    if(!values.is_array() || values.size()!=static_cast<size_t>(length)) throw Error("RASTER_SCHEDULE_RANGE");
  }
  std::vector<Transform2d> out(static_cast<size_t>(length), base);
  if(has_tf) {
    const auto &values=recipe["transformFrames"];
    for(size_t i=0;i<static_cast<size_t>(length);++i) fill_transform_matrix(out[i], values[i]);
  }
  if(has_rf) {
    const auto &values=recipe["rasterEffectsFrames"];
    for(size_t i=0;i<static_cast<size_t>(length);++i) {
      if(!values[i].is_null()) fill_raster_effects(out[i], values[i]);
    }
  }
  return out;
}
Transform2d transform2d(const J &recipe) {
  Transform2d t;
  if(recipe.contains("transform2d")){
    fill_transform_matrix(t, recipe["transform2d"]);
  }
  if(recipe.contains("rasterEffects")){
    fill_raster_effects(t, recipe["rasterEffects"]);
  }
  return t;
}
// CPU reference: opaque Rec.709 YUV420 -> explicit full-range RGB -> linear
// Rec.709 premultiplied opacity over black -> SDR YUV420. Same node feeds
// timeline preview and the actual encoder frame. FP32 reference, not GPU FP16.
void render_opacity_frame(AVFrame *dst, AVFrame *source, int opacity,
                          SwsContext *&scaler,
                          const std::function<void()> &check, const Transform2d &transform = {}, std::vector<float> *linear_capture=nullptr,
                          std::vector<uint8_t> *layer_rgba_out = nullptr) {
  const bool transformed=!transform.matrix_identity();
  if (!layer_rgba_out) ok(av_frame_make_writable(dst));
  if (!source) {
    if (layer_rgba_out) {
      layer_rgba_out->assign(static_cast<size_t>(dst->width) * dst->height * 4, 0);
      return;
    }
    for (int p = 0; p < 3; ++p)
      for (int y = 0; y < (p ? dst->height / 2 : dst->height); ++y)
        std::memset(dst->data[p] + y * dst->linesize[p], p ? 128 : 16,
                    p ? dst->width / 2 : dst->width);
    return;
  }
  if (source->width != dst->width || source->height != dst->height)
    throw Error("SCALING_POLICY_REQUIRED");
  if (source->colorspace != AVCOL_SPC_BT709 ||
      source->color_trc != AVCOL_TRC_BT709 ||
      source->color_primaries != AVCOL_PRI_BT709 ||
      source->color_range != AVCOL_RANGE_MPEG)
    throw Error("COLOR_POLICY_REQUIRED");
  if (opacity < 0 || opacity > 65536) throw Error("OPACITY_RANGE");
  const int *cs = sws_getCoefficients(SWS_CS_ITU709);
  if (opacity == 65536 && transform.identity() && !linear_capture && !layer_rgba_out) {
    scaler = sws_getCachedContext(scaler, source->width, source->height,
      static_cast<AVPixelFormat>(source->format), dst->width, dst->height,
      AV_PIX_FMT_YUV420P, SWS_BILINEAR, nullptr, nullptr, nullptr);
    if (!scaler) throw Error("SCALER_UNAVAILABLE");
    ok(sws_setColorspaceDetails(scaler,cs,0,cs,0,0,1<<16,1<<16));
    if(sws_scale(scaler,source->data,source->linesize,0,source->height,dst->data,dst->linesize)!=dst->height)
      throw Error("SCALING_FAILED");
    return;
  }
  if (source->format != AV_PIX_FMT_YUV420P || source->width > kMaxFrameEdge || source->height > kMaxFrameEdge)
    throw Error("OPACITY_FORMAT_UNSUPPORTED");
  // Pad for swscale SIMD, then pack tightly for transform/opacity index math.
  const int rgb_pad_stride = FFALIGN(source->width * 4, 32);
  std::vector<uint8_t> rgba_pad(
      static_cast<size_t>(rgb_pad_stride) * source->height +
      AV_INPUT_BUFFER_PADDING_SIZE);
  auto deleter = [](SwsContext *c) { sws_freeContext(c); };
  std::unique_ptr<SwsContext, decltype(deleter)> to_rgb(sws_getContext(
    source->width,source->height,AV_PIX_FMT_YUV420P,source->width,source->height,
    AV_PIX_FMT_RGBA,SWS_BILINEAR,nullptr,nullptr,nullptr),deleter);
  std::unique_ptr<SwsContext, decltype(deleter)> to_yuv(sws_getContext(
    source->width,source->height,AV_PIX_FMT_RGBA,dst->width,dst->height,
    AV_PIX_FMT_YUV420P,SWS_BILINEAR,nullptr,nullptr,nullptr),deleter);
  if(!to_rgb || !to_yuv) throw Error("SCALER_UNAVAILABLE");
  ok(sws_setColorspaceDetails(to_rgb.get(),cs,0,cs,1,0,1<<16,1<<16));
  ok(sws_setColorspaceDetails(to_yuv.get(),cs,1,cs,0,0,1<<16,1<<16));
  uint8_t *rgb_pad_data[] = {rgba_pad.data(),nullptr,nullptr,nullptr};
  const int rgb_pad_stride_arr[] = {rgb_pad_stride,0,0,0};
  if(sws_scale(to_rgb.get(),source->data,source->linesize,0,source->height,rgb_pad_data,rgb_pad_stride_arr)!=source->height)
    throw Error("SCALING_FAILED");
  std::vector<uint8_t> rgba(static_cast<size_t>(source->width)*source->height*4);
  for(int y=0;y<source->height;++y){
    std::memcpy(rgba.data()+static_cast<size_t>(y)*source->width*4,
                rgba_pad.data()+static_cast<size_t>(y)*rgb_pad_stride,
                static_cast<size_t>(source->width)*4);
  }
  if(linear_capture)linear_capture->assign(static_cast<size_t>(source->width)*source->height*3,0.f);
  if(layer_rgba_out)layer_rgba_out->assign(static_cast<size_t>(source->width)*source->height*4,0);
  std::array<float,256> linear_lut{};
  std::array<uint8_t,256> lut{};
  auto encode=[](float linear){const float v=linear<.018f?4.5f*linear:1.099f*std::pow(linear,.45f)-.099f;return static_cast<uint8_t>(std::clamp(std::lround(v*255.f),0L,255L));};
  for(int i=0;i<256;++i) {
    const float encoded=i/255.0f;
    linear_lut[i]=encoded < .081f ? encoded/4.5f : std::pow((encoded+.099f)/1.099f,1.f/.45f);
    lut[i]=encode(linear_lut[i]*(opacity/65536.f));
  }
  // Inverse M=T(position) T(anchorPx) R S T(-anchorPx), y points down.
  // Pixel centers x+.5; out-of-source neighbours have transparent coverage0.
  // Interpolate premultiplied LINEAR colour, then composite on the admitted black
  // canvas. Opaque H264 output cannot expose a transferable alpha plane.
  std::vector<uint8_t> input;
  if(transformed || !transform.raster_identity()) input=rgba;
  const double angle=std::fmod(transform.deg,360.0)*3.14159265358979323846/180.0;
  const double cosine=std::cos(angle),sine=std::sin(angle);
  const double ax=transform.ax*source->width,ay=transform.ay*source->height;
  if(!transform.raster_identity()) {
    const double exposure=std::exp2(transform.exposure);
    auto coverage=[&](int px,int py){
      if(px<0||py<0||px>=source->width||py>=source->height)return 0.0;
      const double cx=std::max(0.0,std::min(px+1.0,transform.right*source->width)-std::max(double(px),transform.left*source->width));
      const double cy=std::max(0.0,std::min(py+1.0,transform.bottom*source->height)-std::max(double(py),transform.top*source->height));
      return cx*cy;
    };
    for(int y=0;y<source->height;y++){
      if(check && y%32==0)check();
      for(int x=0;x<source->width;x++){
        const double dx=x+.5-transform.tx-ax,dy=y+.5-transform.ty-ay;
        const double u=transformed?(cosine*dx+sine*dy)/transform.sx+ax-.5:x;
        const double v=transformed?(-sine*dx+cosine*dy)/transform.sy+ay-.5:y;
        double rgb[3]={0,0,0},alpha=0;
        if(u>-1&&v>-1&&u<source->width&&v<source->height){
          const int ix=static_cast<int>(std::floor(u)),iy=static_cast<int>(std::floor(v));const double fx=u-ix,fy=v-iy;
          for(int j=0;j<2;j++)for(int i=0;i<2;i++){
            const int px=ix+i,py=iy+j;const double w=coverage(px,py)*(i?fx:1-fx)*(j?fy:1-fy);
            if(w==0)continue;alpha+=w;
            for(int c=0;c<3;c++)rgb[c]+=linear_lut[input[(static_cast<size_t>(py)*source->width+px)*4+c]]*w;
          }
        }
        const size_t at=(static_cast<size_t>(y)*source->width+x)*4;
        if(alpha>0){
          // Colour is straight LINEAR within covered content. Contrast must not
          // create colour outside transparent crop/transform coverage.
          for(auto &c:rgb)c=((c/alpha)*exposure-.18)*transform.contrast+.18;
          const double luma=.2126*rgb[0]+.7152*rgb[1]+.0722*rgb[2];
          if (layer_rgba_out) {
            for(int c=0;c<3;c++)(*layer_rgba_out)[at+c]=encode(static_cast<float>(luma+transform.saturation*(rgb[c]-luma)));
            (*layer_rgba_out)[at+3]=static_cast<uint8_t>(std::clamp(std::lround(alpha*255.0),0L,255L));
          } else {
            for(auto &c:rgb)c=(luma+transform.saturation*(c-luma))*alpha*(opacity/65536.0);
          }
        }
        if (!layer_rgba_out) {
          for(int c=0;c<3;c++){if(linear_capture)(*linear_capture)[at/4*3+c]=static_cast<float>(rgb[c]);else rgba[at+c]=encode(static_cast<float>(rgb[c]));}
          rgba[at+3]=255;
        }
      }
    }
  } else {
  for(int y=0;y<source->height;++y) {
    if(check && y%32==0) check();
    for(int x=0;x<source->width;++x) {
      const size_t at=(static_cast<size_t>(y)*source->width+x)*4;
      if(!transformed) {
        if (layer_rgba_out) {
          for(int c=0;c<3;++c)(*layer_rgba_out)[at+c]=rgba[at+c];
          (*layer_rgba_out)[at+3]=255;
        } else {
          for(int c=0;c<3;++c){if(linear_capture)(*linear_capture)[at/4*3+c]=linear_lut[rgba[at+c]]*(opacity/65536.f);rgba[at+c]=lut[rgba[at+c]];}
        }
      } else {
        const double dx=x+.5-transform.tx-ax,dy=y+.5-transform.ty-ay;
        const double u=(cosine*dx+sine*dy)/transform.sx+ax-.5;
        const double v=(-sine*dx+cosine*dy)/transform.sy+ay-.5;
        // Reject huge outside coordinates before integer conversion; no clamping
        // to edge texels (that would turn transparent borders into smear).
        if (layer_rgba_out) {
          double rgb[3]={0,0,0},alpha=0;
          if(u>-1 && v>-1 && u<source->width && v<source->height) {
            const int ix=static_cast<int>(std::floor(u)),iy=static_cast<int>(std::floor(v));
            const double fx=u-ix,fy=v-iy;
            for(int j=0;j<2;++j)for(int i=0;i<2;++i) {
              const int px=ix+i,py=iy+j;
              if(px>=0 && py>=0 && px<source->width && py<source->height) {
                const double w=(i?fx:1-fx)*(j?fy:1-fy);
                alpha+=w;
                for(int c=0;c<3;++c)
                  rgb[c]+=linear_lut[input[(static_cast<size_t>(py)*source->width+px)*4+c]]*w;
              }
            }
          }
          if (alpha > 0) {
            for(int c=0;c<3;++c)(*layer_rgba_out)[at+c]=encode(static_cast<float>(rgb[c]/alpha));
            (*layer_rgba_out)[at+3]=static_cast<uint8_t>(std::clamp(std::lround(alpha*255.0),0L,255L));
          }
        } else {
          for(int c=0;c<3;++c)rgba[at+c]=0;
          if(u>-1 && v>-1 && u<source->width && v<source->height) {
            const int ix=static_cast<int>(std::floor(u)),iy=static_cast<int>(std::floor(v));
            const double fx=u-ix,fy=v-iy;
            for(int c=0;c<3;++c) {
              double value=0;
              for(int j=0;j<2;++j)for(int i=0;i<2;++i) {
                const int px=ix+i,py=iy+j;
                if(px>=0 && py>=0 && px<source->width && py<source->height)
                  value+=linear_lut[input[(static_cast<size_t>(py)*source->width+px)*4+c]]*(i?fx:1-fx)*(j?fy:1-fy);
              }
              const float linear=static_cast<float>(value)*(opacity/65536.f);
              if(linear_capture)(*linear_capture)[at/4*3+c]=linear;
              rgba[at+c]=encode(linear);
            }
          }
        }
      }
      if (!layer_rgba_out) rgba[at+3]=255;
    }
  }
  }
  if(linear_capture || layer_rgba_out)return; // keep scene-linear / straight coverage RGBA, NOT intermediate YUV
  const uint8_t *rgb_source[] = {rgba.data(),nullptr,nullptr,nullptr};
  const int rgb_stride[] = {source->width*4,0,0,0};
  if(sws_scale(to_yuv.get(),rgb_source,rgb_stride,0,source->height,dst->data,dst->linesize)!=dst->height)
    throw Error("SCALING_FAILED");
}
// Scene-linear cross dissolve AFTER each leg's transform/opacity. Exactly2
// live decode legs and2 bounded float-RGB buffers; never blend display RGBA128.
void render_dissolve_frame(AVFrame *dst,AVFrame *a,AVFrame *b,int opacity_a,int opacity_b,const Transform2d &ta,const Transform2d &tb,int mix,SwsContext *&scaler,const std::function<void()> &check) {
  if(!a||!b || a->width!=b->width || a->height!=b->height)throw Error("DISSOLVE_SOURCE_MISMATCH");
  if(mix<0||mix>65536)throw Error("DISSOLVE_MIX_RANGE");
  std::vector<float> left,right;
  render_opacity_frame(dst,a,opacity_a,scaler,check,ta,&left);
  render_opacity_frame(dst,b,opacity_b,scaler,check,tb,&right);
  std::vector<uint8_t> rgba(static_cast<size_t>(dst->width)*dst->height*4);
  const float x=mix/65536.f;
  for(int y=0;y<dst->height;y++) {
    if(check && y%32==0)check();
    for(int px=0;px<dst->width;px++){
      const size_t at=static_cast<size_t>(y)*dst->width+px;
      for(int c=0;c<3;c++){
        const float linear=(1-x)*left[at*3+c]+x*right[at*3+c];
        const float encoded=linear<.018f?linear*4.5f:1.099f*std::pow(linear,.45f)-.099f;
        rgba[at*4+c]=static_cast<uint8_t>(std::clamp(std::lround(encoded*255.f),0L,255L));
      }
      rgba[at*4+3]=255;
    }
  }
  auto free=[](SwsContext *p){sws_freeContext(p);};
  std::unique_ptr<SwsContext,decltype(free)> output(sws_getContext(dst->width,dst->height,AV_PIX_FMT_RGBA,dst->width,dst->height,AV_PIX_FMT_YUV420P,SWS_BILINEAR,nullptr,nullptr,nullptr),free);
  if(!output)throw Error("SCALER_UNAVAILABLE");
  const int *cs=sws_getCoefficients(SWS_CS_ITU709);ok(sws_setColorspaceDetails(output.get(),cs,1,cs,0,0,1<<16,1<<16));
  const uint8_t *data[]={rgba.data(),nullptr,nullptr,nullptr};const int stride[]={dst->width*4,0,0,0};
  if(sws_scale(output.get(),data,stride,0,dst->height,dst->data,dst->linesize)!=dst->height)throw Error("SCALING_FAILED");
}
double clamp01(double x){return x<0?0:x>1?1:x;}
double luma_smoothstep(double edge0,double edge1,double x){
  if(edge0==edge1)return x<edge0?0:1;
  const double t=clamp01((x-edge0)/(edge1-edge0));
  return t*t*(3-2*t);
}
double parse_progress(const J &p){
  keys(p,{"n","d"});
  if(!p["n"].is_string())throw Error("RECIPE_TYPE");
  const auto str=p["n"].get<std::string>();
  if(str.empty()||str.size()>19||str.find_first_not_of("0123456789")!=std::string::npos)throw Error("RECIPE_RANGE");
  const auto n=std::stoll(str);
  const auto d=integer(p,"d",1,1000000000);
  if(n<0||n>d)throw Error("RECIPE_RANGE");
  if(n==0)return 0;
  if(n==d)return 1;
  return static_cast<double>(n)/static_cast<double>(d);
}
struct LumaWipe {
  double p=0;
  double softness=0.1;
  bool invert=false;
};
LumaWipe parse_luma_wipe(const J &v,const J *progress=nullptr){
  if(!v.is_object()||!v.contains("softness")||!v.contains("invert"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(!v["softness"].is_number()||!v["invert"].is_boolean())throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const double s=v["softness"].get<double>();
  if(!(s>=0.001 && s<=0.5))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  LumaWipe w;
  w.softness=s;
  w.invert=v["invert"].get<bool>();
  if(progress)w.p=parse_progress(*progress);
  else if(v.contains("p"))w.p=parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(w.p<0||w.p>1)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return w;
}
// Incoming-luma wipe AFTER each leg's transform/opacity, reusing the admitted
// two-leg linear buffers. Never falls back to a uniform dissolve mix.
void render_luma_wipe_frame(AVFrame *dst,AVFrame *a,AVFrame *b,int opacity_a,int opacity_b,const Transform2d &ta,const Transform2d &tb,const LumaWipe &wipe,SwsContext *&scaler,const std::function<void()> &check) {
  if(!a||!b || a->width!=b->width || a->height!=b->height)throw Error("DISSOLVE_SOURCE_MISMATCH");
  std::vector<float> left,right;
  render_opacity_frame(dst,a,opacity_a,scaler,check,ta,&left);
  render_opacity_frame(dst,b,opacity_b,scaler,check,tb,&right);
  std::vector<uint8_t> rgba(static_cast<size_t>(dst->width)*dst->height*4);
  for(int y=0;y<dst->height;y++) {
    if(check && y%32==0)check();
    for(int px=0;px<dst->width;px++){
      const size_t at=static_cast<size_t>(y)*dst->width+px;
      float rgb[3];
      if(wipe.p<=0){
        for(int c=0;c<3;c++)rgb[c]=left[at*3+c];
      }else if(wipe.p>=1){
        for(int c=0;c<3;c++)rgb[c]=right[at*3+c];
      }else{
        const float br=right[at*3],bg=right[at*3+1],bb=right[at*3+2];
        double m=.2126*br+.7152*bg+.0722*bb;
        if(wipe.invert)m=1-m;
        m=clamp01(m);
        const double threshold=1+wipe.softness-wipe.p*(1+2*wipe.softness);
        const double w=luma_smoothstep(threshold-wipe.softness,threshold+wipe.softness,m);
        for(int c=0;c<3;c++)rgb[c]=static_cast<float>((1-w)*left[at*3+c]+w*right[at*3+c]);
      }
      for(int c=0;c<3;c++){
        const float encoded=rgb[c]<.018f?rgb[c]*4.5f:1.099f*std::pow(rgb[c],.45f)-.099f;
        rgba[at*4+c]=static_cast<uint8_t>(std::clamp(std::lround(encoded*255.f),0L,255L));
      }
      rgba[at*4+3]=255;
    }
  }
  auto free=[](SwsContext *p){sws_freeContext(p);};
  std::unique_ptr<SwsContext,decltype(free)> output(sws_getContext(dst->width,dst->height,AV_PIX_FMT_RGBA,dst->width,dst->height,AV_PIX_FMT_YUV420P,SWS_BILINEAR,nullptr,nullptr,nullptr),free);
  if(!output)throw Error("SCALER_UNAVAILABLE");
  const int *cs=sws_getCoefficients(SWS_CS_ITU709);ok(sws_setColorspaceDetails(output.get(),cs,1,cs,0,0,1<<16,1<<16));
  const uint8_t *data[]={rgba.data(),nullptr,nullptr,nullptr};const int stride[]={dst->width*4,0,0,0};
  if(sws_scale(output.get(),data,stride,0,dst->height,dst->data,dst->linesize)!=dst->height)throw Error("SCALING_FAILED");
}

struct PushTransition {
  double p=0;
  std::string direction="left";
};
static int round_half_even(double x){
  const double f=std::floor(x);
  const double frac=x-f;
  if(frac<0.5)return static_cast<int>(f);
  if(frac>0.5)return static_cast<int>(f)+1;
  const int fi=static_cast<int>(f);
  return (fi%2==0)?fi:fi+1;
}
static int push_even_displacement(double p,int extent){
  if(extent<2||(extent&1)!=0)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(p<=0)return 0;
  if(p>=1)return extent;
  return 2*round_half_even(p*static_cast<double>(extent)/2.0);
}
PushTransition parse_push_transition(const J &v,const J *progress=nullptr){
  if(!v.is_object()||!v.contains("direction"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(!v["direction"].is_string())throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const auto dir=v["direction"].get<std::string>();
  if(dir!="left"&&dir!="right"&&dir!="up"&&dir!="down")throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  PushTransition t;
  t.direction=dir;
  if(progress)t.p=parse_progress(*progress);
  else if(v.contains("p"))t.p=parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(t.p<0||t.p>1)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return t;
}
// Push transition AFTER each leg's transform/opacity. Even-pixel displacement
// keeps 4:2:0 chroma alignment; no interpolation/mixing between legs.
void render_push_frame(AVFrame *dst,AVFrame *a,AVFrame *b,int opacity_a,int opacity_b,const Transform2d &ta,const Transform2d &tb,const PushTransition &push,SwsContext *&scaler,const std::function<void()> &check) {
  if(!a||!b || a->width!=b->width || a->height!=b->height)throw Error("DISSOLVE_SOURCE_MISMATCH");
  std::vector<float> left,right;
  render_opacity_frame(dst,a,opacity_a,scaler,check,ta,&left);
  render_opacity_frame(dst,b,opacity_b,scaler,check,tb,&right);
  const int W=dst->width,H=dst->height;
  const bool horizontal=push.direction=="left"||push.direction=="right";
  const int extent=horizontal?W:H;
  int s=push_even_displacement(push.p,extent);
  if(push.direction=="right"||push.direction=="down")s=-s;
  std::vector<uint8_t> rgba(static_cast<size_t>(W)*H*4);
  for(int y=0;y<H;y++){
    if(check && y%32==0)check();
    for(int x=0;x<W;x++){
      const size_t at=static_cast<size_t>(y)*W+x;
      int sx=x,sy=y;
      int ox=x,oy=y;
      if(push.direction=="left"){sx=x+s; ox=x+s-W;}
      else if(push.direction=="right"){sx=x+s; ox=x+s+W;} // s is negative for right
      else if(push.direction=="up"){sy=y+s; oy=y+s-H;}
      else {sy=y+s; oy=y+s+H;} // down, s negative
      float rgb[3]={0,0,0};
      bool took=false;
      if(horizontal){
        if(sx>=0 && sx<W){
          const size_t src=static_cast<size_t>(y)*W+sx;
          for(int c=0;c<3;c++)rgb[c]=left[src*3+c];
          took=true;
        } else if(ox>=0 && ox<W){
          const size_t src=static_cast<size_t>(y)*W+ox;
          for(int c=0;c<3;c++)rgb[c]=right[src*3+c];
          took=true;
        }
      } else {
        if(sy>=0 && sy<H){
          const size_t src=static_cast<size_t>(sy)*W+x;
          for(int c=0;c<3;c++)rgb[c]=left[src*3+c];
          took=true;
        } else if(oy>=0 && oy<H){
          const size_t src=static_cast<size_t>(oy)*W+x;
          for(int c=0;c<3;c++)rgb[c]=right[src*3+c];
          took=true;
        }
      }
      (void)took;
      for(int c=0;c<3;c++){
        const float encoded=rgb[c]<.018f?rgb[c]*4.5f:1.099f*std::pow(rgb[c],.45f)-.099f;
        rgba[at*4+c]=static_cast<uint8_t>(std::clamp(std::lround(encoded*255.f),0L,255L));
      }
      rgba[at*4+3]=255;
    }
  }
  auto free=[](SwsContext *p){sws_freeContext(p);};
  std::unique_ptr<SwsContext,decltype(free)> output(sws_getContext(dst->width,dst->height,AV_PIX_FMT_RGBA,dst->width,dst->height,AV_PIX_FMT_YUV420P,SWS_BILINEAR,nullptr,nullptr,nullptr),free);
  if(!output)throw Error("SCALER_UNAVAILABLE");
  const int *cs=sws_getCoefficients(SWS_CS_ITU709);ok(sws_setColorspaceDetails(output.get(),cs,1,cs,0,0,1<<16,1<<16));
  const uint8_t *data[]={rgba.data(),nullptr,nullptr,nullptr};const int stride[]={dst->width*4,0,0,0};
  if(sws_scale(output.get(),data,stride,0,dst->height,dst->data,dst->linesize)!=dst->height)throw Error("SCALING_FAILED");
}



struct SlideTransition {
  double p=0;
  std::string direction="left";
};
SlideTransition parse_slide_transition(const J &v,const J *progress=nullptr){
  if(!v.is_object()||!v.contains("direction"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(!v["direction"].is_string())throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const auto dir=v["direction"].get<std::string>();
  if(dir!="left"&&dir!="right"&&dir!="up"&&dir!="down")throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  SlideTransition t;
  t.direction=dir;
  if(progress)t.p=parse_progress(*progress);
  else if(v.contains("p"))t.p=parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(t.p<0||t.p>1)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return t;
}
void render_slide_frame(AVFrame *dst,AVFrame *a,AVFrame *b,int opacity_a,int opacity_b,const Transform2d &ta,const Transform2d &tb,const SlideTransition &slide,SwsContext *&scaler,const std::function<void()> &check) {
  if(!a||!b || a->width!=b->width || a->height!=b->height)throw Error("DISSOLVE_SOURCE_MISMATCH");
  std::vector<float> left,right;
  render_opacity_frame(dst,a,opacity_a,scaler,check,ta,&left);
  render_opacity_frame(dst,b,opacity_b,scaler,check,tb,&right);
  const int W=dst->width,H=dst->height;
  const bool horizontal=slide.direction=="left"||slide.direction=="right";
  const int extent=horizontal?W:H;
  const int s=push_even_displacement(slide.p,extent);
  std::vector<uint8_t> rgba(static_cast<size_t>(W)*H*4);
  for(int y=0;y<H;y++){
    if(check && y%32==0)check();
    for(int x=0;x<W;x++){
      const size_t at=static_cast<size_t>(y)*W+x;
      float rgb[3];
      for(int c=0;c<3;c++)rgb[c]=left[at*3+c];
      bool cover=false;
      int sx=x,sy=y;
      if(slide.direction=="left"){
        if(x<s){cover=true; sx=x+W-s;}
      } else if(slide.direction=="right"){
        if(x>=W-s){cover=true; sx=x-W+s;}
      } else if(slide.direction=="up"){
        if(y<s){cover=true; sy=y+H-s;}
      } else {
        if(y>=H-s){cover=true; sy=y-H+s;}
      }
      if(cover && sx>=0 && sx<W && sy>=0 && sy<H){
        const size_t src=static_cast<size_t>(sy)*W+sx;
        for(int c=0;c<3;c++)rgb[c]=right[src*3+c];
      }
      for(int c=0;c<3;c++){
        const float encoded=rgb[c]<.018f?rgb[c]*4.5f:1.099f*std::pow(rgb[c],.45f)-.099f;
        rgba[at*4+c]=static_cast<uint8_t>(std::clamp(std::lround(encoded*255.f),0L,255L));
      }
      rgba[at*4+3]=255;
    }
  }
  auto free=[](SwsContext *p){sws_freeContext(p);};
  std::unique_ptr<SwsContext,decltype(free)> output(sws_getContext(dst->width,dst->height,AV_PIX_FMT_RGBA,dst->width,dst->height,AV_PIX_FMT_YUV420P,SWS_BILINEAR,nullptr,nullptr,nullptr),free);
  if(!output)throw Error("SCALER_UNAVAILABLE");
  const int *cs=sws_getCoefficients(SWS_CS_ITU709);ok(sws_setColorspaceDetails(output.get(),cs,1,cs,0,0,1<<16,1<<16));
  const uint8_t *data[]={rgba.data(),nullptr,nullptr,nullptr};const int stride[]={dst->width*4,0,0,0};
  if(sws_scale(output.get(),data,stride,0,dst->height,dst->data,dst->linesize)!=dst->height)throw Error("SCALING_FAILED");
}

struct WipeTransition {
  double p=0;
  std::string direction="left";
};
int wipe_even_boundary(double p, int extent) {
  return push_even_displacement(p, extent);
}
WipeTransition parse_wipe_transition(const J &v,const J *progress=nullptr){
  if(!v.is_object()||!v.contains("direction"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(!v["direction"].is_string())throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const auto dir=v["direction"].get<std::string>();
  if(dir!="left"&&dir!="right"&&dir!="up"&&dir!="down")throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  WipeTransition t;
  t.direction=dir;
  if(progress)t.p=parse_progress(*progress);
  else if(v.contains("p"))t.p=parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(t.p<0||t.p>1)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return t;
}
void render_wipe_frame(AVFrame *dst,AVFrame *a,AVFrame *b,int opacity_a,int opacity_b,const Transform2d &ta,const Transform2d &tb,const WipeTransition &wipe,SwsContext *&scaler,const std::function<void()> &check) {
  if(!a||!b || a->width!=b->width || a->height!=b->height)throw Error("DISSOLVE_SOURCE_MISMATCH");
  const int W=dst->width,H=dst->height;
  const bool horizontal=wipe.direction=="left"||wipe.direction=="right";
  const int extent=horizontal?W:H;
  const int boundary=wipe_even_boundary(wipe.p,extent);
  if(boundary==0){render_opacity_frame(dst,a,opacity_a,scaler,check,ta);return;}
  if(boundary==extent){render_opacity_frame(dst,b,opacity_b,scaler,check,tb);return;}
  std::vector<float> left,right;
  render_opacity_frame(dst,a,opacity_a,scaler,check,ta,&left);
  render_opacity_frame(dst,b,opacity_b,scaler,check,tb,&right);
  std::vector<uint8_t> rgba(static_cast<size_t>(W)*H*4);
  for(int y=0;y<H;y++){
    if(check && y%32==0)check();
    for(int x=0;x<W;x++){
      const size_t at=static_cast<size_t>(y)*W+x;
      bool use_incoming=false;
      if(wipe.direction=="left"){
        use_incoming=(x<boundary);
      } else if(wipe.direction=="right"){
        use_incoming=(x>=W-boundary);
      } else if(wipe.direction=="up"){
        use_incoming=(y<boundary);
      } else {
        use_incoming=(y>=H-boundary);
      }
      const float *src=use_incoming?&right[at*3]:&left[at*3];
      for(int c=0;c<3;c++){
        const float encoded=src[c]<.018f?src[c]*4.5f:1.099f*std::pow(src[c],.45f)-.099f;
        rgba[at*4+c]=static_cast<uint8_t>(std::clamp(std::lround(encoded*255.f),0L,255L));
      }
      rgba[at*4+3]=255;
    }
  }
  auto free=[](SwsContext *p){sws_freeContext(p);};
  std::unique_ptr<SwsContext,decltype(free)> output(sws_getContext(dst->width,dst->height,AV_PIX_FMT_RGBA,dst->width,dst->height,AV_PIX_FMT_YUV420P,SWS_BILINEAR,nullptr,nullptr,nullptr),free);
  if(!output)throw Error("SCALER_UNAVAILABLE");
  const int *cs=sws_getCoefficients(SWS_CS_ITU709);ok(sws_setColorspaceDetails(output.get(),cs,1,cs,0,0,1<<16,1<<16));
  const uint8_t *data[]={rgba.data(),nullptr,nullptr,nullptr};const int stride[]={dst->width*4,0,0,0};
  if(sws_scale(output.get(),data,stride,0,dst->height,dst->data,dst->linesize)!=dst->height)throw Error("SCALING_FAILED");
}

struct DipToColorTransition {
  double p=0;
  uint8_t color_rgb[3]={0,0,0};
};
DipToColorTransition parse_dip_to_color_transition(const J &v,const J *progress=nullptr){
  if(!v.is_object()||!v.contains("colorRgb"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const auto &rgb=v["colorRgb"];
  if(!rgb.is_array()||rgb.size()!=3)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  DipToColorTransition t;
  for(int c=0;c<3;c++){
    const auto &item=rgb[c];
    if(!item.is_number_integer()||item.is_boolean())throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
    const auto val=item.get<int64_t>();
    if(val<0||val>255)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
    t.color_rgb[c]=static_cast<uint8_t>(val);
  }
  if(progress)t.p=parse_progress(*progress);
  else if(v.contains("p"))t.p=parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if(t.p<0||t.p>1)throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return t;
}
void render_dip_to_color_frame(AVFrame *dst,AVFrame *a,AVFrame *b,int opacity_a,int opacity_b,const Transform2d &ta,const Transform2d &tb,const DipToColorTransition &dip,SwsContext *&scaler,const std::function<void()> &check) {
  if(!a||!b || a->width!=b->width || a->height!=b->height)throw Error("DISSOLVE_SOURCE_MISMATCH");
  if(dip.p<=0.0){render_opacity_frame(dst,a,opacity_a,scaler,check,ta);return;}
  if(dip.p>=1.0){render_opacity_frame(dst,b,opacity_b,scaler,check,tb);return;}
  const int W=dst->width,H=dst->height;
  float dip_linear[3];
  for(int c=0;c<3;c++){
    const float enc=dip.color_rgb[c]/255.0f;
    dip_linear[c]=(enc<0.081f)?(enc/4.5f):std::pow((enc+0.099f)/1.099f,1.0f/0.45f);
  }
  std::vector<uint8_t> rgba(static_cast<size_t>(W)*H*4);
  if(dip.p==0.5){
    for(int y=0;y<H;y++){
      if(check && y%32==0)check();
      for(int x=0;x<W;x++){
        const size_t at=static_cast<size_t>(y)*W+x;
        rgba[at*4+0]=dip.color_rgb[0];
        rgba[at*4+1]=dip.color_rgb[1];
        rgba[at*4+2]=dip.color_rgb[2];
        rgba[at*4+3]=255;
      }
    }
  } else if(dip.p<0.5){
    std::vector<float> left;
    render_opacity_frame(dst,a,opacity_a,scaler,check,ta,&left);
    const float w=static_cast<float>(dip.p*2.0);
    for(int y=0;y<H;y++){
      if(check && y%32==0)check();
      for(int x=0;x<W;x++){
        const size_t at=static_cast<size_t>(y)*W+x;
        for(int c=0;c<3;c++){
          const float linear=(1.0f-w)*left[at*3+c]+w*dip_linear[c];
          const float encoded=linear<0.018f?linear*4.5f:1.099f*std::pow(linear,0.45f)-0.099f;
          rgba[at*4+c]=static_cast<uint8_t>(std::clamp(std::lround(encoded*255.f),0L,255L));
        }
        rgba[at*4+3]=255;
      }
    }
  } else {
    std::vector<float> right;
    render_opacity_frame(dst,b,opacity_b,scaler,check,tb,&right);
    const float w=static_cast<float>((dip.p-0.5)*2.0);
    for(int y=0;y<H;y++){
      if(check && y%32==0)check();
      for(int x=0;x<W;x++){
        const size_t at=static_cast<size_t>(y)*W+x;
        for(int c=0;c<3;c++){
          const float linear=(1.0f-w)*dip_linear[c]+w*right[at*3+c];
          const float encoded=linear<0.018f?linear*4.5f:1.099f*std::pow(linear,0.45f)-0.099f;
          rgba[at*4+c]=static_cast<uint8_t>(std::clamp(std::lround(encoded*255.f),0L,255L));
        }
        rgba[at*4+3]=255;
      }
    }
  }
  auto free=[](SwsContext *p){sws_freeContext(p);};
  std::unique_ptr<SwsContext,decltype(free)> output(sws_getContext(dst->width,dst->height,AV_PIX_FMT_RGBA,dst->width,dst->height,AV_PIX_FMT_YUV420P,SWS_BILINEAR,nullptr,nullptr,nullptr),free);
  if(!output)throw Error("SCALER_UNAVAILABLE");
  const int *cs=sws_getCoefficients(SWS_CS_ITU709);ok(sws_setColorspaceDetails(output.get(),cs,1,cs,0,0,1<<16,1<<16));
  const uint8_t *data[]={rgba.data(),nullptr,nullptr,nullptr};const int stride[]={dst->width*4,0,0,0};
  if(sws_scale(output.get(),data,stride,0,dst->height,dst->data,dst->linesize)!=dst->height)throw Error("SCALING_FAILED");
}

struct IrisWipeTransition {
  double p = 0.0;
  std::string mode = "open";
};
IrisWipeTransition parse_iris_wipe_transition(const J &v, const J *progress = nullptr) {
  if (!v.is_object() || !v.contains("mode") || !v["mode"].is_string())
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const auto mode = v["mode"].get<std::string>();
  if (mode != "open" && mode != "close")
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  IrisWipeTransition t;
  t.mode = mode;
  if (progress) t.p = parse_progress(*progress);
  else if (v.contains("p")) t.p = parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if (!std::isfinite(t.p) || t.p < 0.0 || t.p > 1.0)
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return t;
}
void render_iris_wipe_frame(AVFrame *dst, AVFrame *a, AVFrame *b, int opacity_a, int opacity_b, const Transform2d &ta, const Transform2d &tb, const IrisWipeTransition &iris, SwsContext *&scaler, const std::function<void()> &check) {
  if (!a || !b || a->width != b->width || a->height != b->height)
    throw Error("DISSOLVE_SOURCE_MISMATCH");
  if (iris.p <= 0.0) { render_opacity_frame(dst, a, opacity_a, scaler, check, ta); return; }
  if (iris.p >= 1.0) { render_opacity_frame(dst, b, opacity_b, scaler, check, tb); return; }
  std::vector<float> left, right;
  render_opacity_frame(dst, a, opacity_a, scaler, check, ta, &left);
  render_opacity_frame(dst, b, opacity_b, scaler, check, tb, &right);
  const int W = dst->width, H = dst->height;
  const double cx = W * 0.5, cy = H * 0.5;
  const double r_max = std::hypot(cx, cy);
  const bool is_open = (iris.mode == "open");
  const double radius = is_open ? (iris.p * r_max) : ((1.0 - iris.p) * r_max);
  const double r2 = radius * radius;
  std::vector<uint8_t> rgba(static_cast<size_t>(W) * H * 4);
  for (int y = 0; y < H; y++) {
    if (check && y % 32 == 0) check();
    const double dy = (y + 0.5) - cy;
    const double dy2 = dy * dy;
    for (int x = 0; x < W; x++) {
      const double dx = (x + 0.5) - cx;
      const double d2 = dx * dx + dy2;
      const bool use_incoming = is_open ? (d2 <= r2) : (d2 > r2);
      const size_t at = static_cast<size_t>(y) * W + x;
      const float *src = use_incoming ? &right[at * 3] : &left[at * 3];
      for (int c = 0; c < 3; c++) {
        const float linear = src[c];
        const float encoded = linear < 0.018f ? linear * 4.5f : 1.099f * std::pow(linear, 0.45f) - 0.099f;
        rgba[at * 4 + c] = static_cast<uint8_t>(std::clamp(std::lround(encoded * 255.f), 0L, 255L));
      }
      rgba[at * 4 + 3] = 255;
    }
  }
  auto free = [](SwsContext *p) { sws_freeContext(p); };
  std::unique_ptr<SwsContext, decltype(free)> output(
      sws_getContext(dst->width, dst->height, AV_PIX_FMT_RGBA, dst->width, dst->height, AV_PIX_FMT_YUV420P, SWS_BILINEAR, nullptr, nullptr, nullptr),
      free);
  if (!output) throw Error("SCALER_UNAVAILABLE");
  const int *cs = sws_getCoefficients(SWS_CS_ITU709);
  ok(sws_setColorspaceDetails(output.get(), cs, 1, cs, 0, 0, 1 << 16, 1 << 16));
  const uint8_t *data[] = {rgba.data(), nullptr, nullptr, nullptr};
  const int stride[] = {dst->width * 4, 0, 0, 0};
  if (sws_scale(output.get(), data, stride, 0, dst->height, dst->data, dst->linesize) != dst->height)
    throw Error("SCALING_FAILED");
}

struct ClockWipeTransition {
  double p = 0.0;
  std::string direction = "clockwise";
};
ClockWipeTransition parse_clock_wipe_transition(const J &v, const J *progress = nullptr) {
  if (!v.is_object() || !v.contains("direction") || !v["direction"].is_string())
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const auto direction = v["direction"].get<std::string>();
  if (direction != "clockwise" && direction != "counterClockwise")
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  ClockWipeTransition t;
  t.direction = direction;
  if (progress) t.p = parse_progress(*progress);
  else if (v.contains("p")) t.p = parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if (!std::isfinite(t.p) || t.p < 0.0 || t.p > 1.0)
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return t;
}
void render_clock_wipe_frame(AVFrame *dst, AVFrame *a, AVFrame *b, int opacity_a, int opacity_b, const Transform2d &ta, const Transform2d &tb, const ClockWipeTransition &clock, SwsContext *&scaler, const std::function<void()> &check) {
  if (!a || !b || a->width != b->width || a->height != b->height)
    throw Error("DISSOLVE_SOURCE_MISMATCH");
  if (clock.p <= 0.0) { render_opacity_frame(dst, a, opacity_a, scaler, check, ta); return; }
  if (clock.p >= 1.0) { render_opacity_frame(dst, b, opacity_b, scaler, check, tb); return; }
  std::vector<float> left, right;
  render_opacity_frame(dst, a, opacity_a, scaler, check, ta, &left);
  render_opacity_frame(dst, b, opacity_b, scaler, check, tb, &right);
  constexpr double kTwoPi = 6.28318530717958647692;
  const int W = dst->width, H = dst->height;
  const double cx = W * 0.5, cy = H * 0.5;
  const bool is_cw = (clock.direction == "clockwise");
  const double sweep = clock.p * kTwoPi;
  std::vector<uint8_t> rgba(static_cast<size_t>(W) * H * 4);
  for (int y = 0; y < H; y++) {
    if (check && y % 32 == 0) check();
    const double dy = (y + 0.5) - cy;
    for (int x = 0; x < W; x++) {
      const double dx = (x + 0.5) - cx;
      double theta = 0.0;
      if (dx != 0.0 || dy != 0.0) {
        theta = is_cw ? std::atan2(dx, -dy) : std::atan2(-dx, -dy);
        if (theta < 0.0) theta += kTwoPi;
        if (theta >= kTwoPi) theta = 0.0;
      }
      const bool use_incoming = (theta < sweep);
      const size_t at = static_cast<size_t>(y) * W + x;
      const float *src = use_incoming ? &right[at * 3] : &left[at * 3];
      for (int c = 0; c < 3; c++) {
        const float linear = src[c];
        const float encoded = linear < 0.018f ? linear * 4.5f : 1.099f * std::pow(linear, 0.45f) - 0.099f;
        rgba[at * 4 + c] = static_cast<uint8_t>(std::clamp(std::lround(encoded * 255.f), 0L, 255L));
      }
      rgba[at * 4 + 3] = 255;
    }
  }
  auto free = [](SwsContext *p) { sws_freeContext(p); };
  std::unique_ptr<SwsContext, decltype(free)> output(
      sws_getContext(dst->width, dst->height, AV_PIX_FMT_RGBA, dst->width, dst->height, AV_PIX_FMT_YUV420P, SWS_BILINEAR, nullptr, nullptr, nullptr),
      free);
  if (!output) throw Error("SCALER_UNAVAILABLE");
  const int *cs = sws_getCoefficients(SWS_CS_ITU709);
  ok(sws_setColorspaceDetails(output.get(), cs, 1, cs, 0, 0, 1 << 16, 1 << 16));
  const uint8_t *data[] = {rgba.data(), nullptr, nullptr, nullptr};
  const int stride[] = {dst->width * 4, 0, 0, 0};
  if (sws_scale(output.get(), data, stride, 0, dst->height, dst->data, dst->linesize) != dst->height)
    throw Error("SCALING_FAILED");
}

struct ZoomTransition {
  double p = 0.0;
  std::string mode = "zoomIn";
};
ZoomTransition parse_zoom_transition(const J &v, const J *progress = nullptr) {
  if (!v.is_object() || !v.contains("mode") || !v["mode"].is_string())
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  const auto mode = v["mode"].get<std::string>();
  if (mode != "zoomIn" && mode != "zoomOut")
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  ZoomTransition t;
  t.mode = mode;
  if (progress) t.p = parse_progress(*progress);
  else if (v.contains("p")) t.p = parse_progress(v["p"]);
  else throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  if (!std::isfinite(t.p) || t.p < 0.0 || t.p > 1.0)
    throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
  return t;
}
void render_zoom_frame(AVFrame *dst, AVFrame *a, AVFrame *b, int opacity_a, int opacity_b, const Transform2d &ta, const Transform2d &tb, const ZoomTransition &zoom, SwsContext *&scaler, const std::function<void()> &check) {
  if (!a || !b || a->width != b->width || a->height != b->height)
    throw Error("DISSOLVE_SOURCE_MISMATCH");
  if (zoom.p <= 0.0) { render_opacity_frame(dst, a, opacity_a, scaler, check, ta); return; }
  if (zoom.p >= 1.0) { render_opacity_frame(dst, b, opacity_b, scaler, check, tb); return; }
  std::vector<float> left, right;
  render_opacity_frame(dst, a, opacity_a, scaler, check, ta, &left);
  render_opacity_frame(dst, b, opacity_b, scaler, check, tb, &right);
  const int W = dst->width, H = dst->height;
  const double cx = W * 0.5, cy = H * 0.5;
  constexpr double Z = 2.0;
  const bool is_in = (zoom.mode == "zoomIn");
  const double sA = is_in ? (1.0 + (Z - 1.0) * zoom.p) : (1.0 - (1.0 - 1.0 / Z) * zoom.p);
  const double sB = is_in ? (Z - (Z - 1.0) * zoom.p) : (1.0 / Z + (1.0 - 1.0 / Z) * zoom.p);
  const double inv_sA = 1.0 / sA;
  const double inv_sB = 1.0 / sB;
  const double inv_p = 1.0 - zoom.p;
  auto sample_bilinear = [W, H](const std::vector<float> &buf, double u, double v, double out[3]) {
    out[0] = out[1] = out[2] = 0.0;
    if (u > -1.0 && v > -1.0 && u < W && v < H) {
      const int ix = static_cast<int>(std::floor(u));
      const int iy = static_cast<int>(std::floor(v));
      const double fx = u - ix, fy = v - iy;
      for (int j = 0; j < 2; j++) {
        for (int i = 0; i < 2; i++) {
          const int px = ix + i, py = iy + j;
          if (px < 0 || py < 0 || px >= W || py >= H) continue;
          const double w = (i ? fx : 1.0 - fx) * (j ? fy : 1.0 - fy);
          const float *src = &buf[(static_cast<size_t>(py) * W + px) * 3];
          out[0] += w * src[0];
          out[1] += w * src[1];
          out[2] += w * src[2];
        }
      }
    }
  };
  std::vector<uint8_t> rgba(static_cast<size_t>(W) * H * 4);
  for (int y = 0; y < H; y++) {
    if (check && y % 32 == 0) check();
    const double dy = (y + 0.5) - cy;
    const double vA = dy * inv_sA + cy - 0.5;
    const double vB = dy * inv_sB + cy - 0.5;
    for (int x = 0; x < W; x++) {
      const double dx = (x + 0.5) - cx;
      const double uA = dx * inv_sA + cx - 0.5;
      const double uB = dx * inv_sB + cx - 0.5;
      double a_rgb[3], b_rgb[3];
      sample_bilinear(left, uA, vA, a_rgb);
      sample_bilinear(right, uB, vB, b_rgb);
      const size_t at = static_cast<size_t>(y) * W + x;
      for (int c = 0; c < 3; c++) {
        const float linear = std::clamp(static_cast<float>(inv_p * a_rgb[c] + zoom.p * b_rgb[c]), 0.0f, 1.0f);
        const float encoded = linear < 0.018f ? linear * 4.5f : 1.099f * std::pow(linear, 0.45f) - 0.099f;
        rgba[at * 4 + c] = static_cast<uint8_t>(std::clamp(std::lround(encoded * 255.f), 0L, 255L));
      }
      rgba[at * 4 + 3] = 255;
    }
  }
  auto free = [](SwsContext *p) { sws_freeContext(p); };
  std::unique_ptr<SwsContext, decltype(free)> output(
      sws_getContext(dst->width, dst->height, AV_PIX_FMT_RGBA, dst->width, dst->height, AV_PIX_FMT_YUV420P, SWS_BILINEAR, nullptr, nullptr, nullptr),
      free);
  if (!output) throw Error("SCALER_UNAVAILABLE");
  const int *cs = sws_getCoefficients(SWS_CS_ITU709);
  ok(sws_setColorspaceDetails(output.get(), cs, 1, cs, 0, 0, 1 << 16, 1 << 16));
  const uint8_t *data[] = {rgba.data(), nullptr, nullptr, nullptr};
  const int stride[] = {dst->width * 4, 0, 0, 0};
  if (sws_scale(output.get(), data, stride, 0, dst->height, dst->data, dst->linesize) != dst->height)
    throw Error("SCALING_FAILED");
}

struct Output {
  AVFormatContext *format = nullptr;
  AVCodecContext *encoder = nullptr;
  AVStream *stream = nullptr;
  AVFrame *frame = nullptr;
  AVPacket *packet = nullptr;
  SwsContext *scaler = nullptr;
  std::unique_ptr<AudioEncoder> audio;
  ~Output() {
    sws_freeContext(scaler);
    av_packet_free(&packet);
    owned_frame_free(&frame);
    avcodec_free_context(&encoder);
    if (format) {
      if (format->pb)
        avio_closep(&format->pb);
      avformat_free_context(format);
    }
  }
  void open(const std::string &path, int w, int h, AVRational fps,
            const J &audio_recipe = nullptr) {
    // Creation must not overwrite any existing file. Publication is a separate
    // host transaction.
    if (!std::filesystem::path(path).is_absolute() ||
        std::filesystem::exists(path))
      throw Error("OUTPUT_MUST_BE_NEW_LOCAL_PATH");
    ok(avformat_alloc_output_context2(&format, nullptr, "mp4", nullptr));
    const auto *codec = avcodec_find_encoder_by_name("libx264");
    if (!codec)
      throw Error("ENCODER_UNAVAILABLE");
    encoder = avcodec_alloc_context3(codec);
    if (!encoder)
      throw Error("OUT_OF_MEMORY");
    encoder->width = w;
    encoder->height = h;
    encoder->pix_fmt = AV_PIX_FMT_YUV420P;
    encoder->time_base = av_inv_q(fps);
    encoder->framerate = fps;
    encoder->thread_count = 2;
    encoder->gop_size = 30;
    encoder->max_b_frames = 0;
    // Pick a real H.264 level for this frame size (not a fake SPS label).
    // Level 4.0 MaxFS=8192 blocks 4K (~32400 MB). 5.1 covers 4K; 6.2 is the
    // H.264 ceiling (MaxFS 139264). Beyond that we refuse — schema 8192² is
    // not an H.264 frame size.
    const int64_t mb = ((w + 15) / 16) * ((h + 15) / 16);
    const char *level = "4.0";
    int64_t max_rate = 20000000, buffer = 25000000;
    if (mb > 139264)
      throw Error("ENCODER_LEVEL_LIMIT");
    else if (mb > 36864) {
      level = "6.2";
      max_rate = 480000000;
      buffer = 480000000;
    } else if (mb > 22080) {
      level = "5.1";
      max_rate = 160000000;
      buffer = 160000000;
    } else if (mb > 8192) {
      level = "5.0";
      max_rate = 135000000;
      buffer = 135000000;
    }
    encoder->rc_max_rate = max_rate;
    encoder->rc_buffer_size = buffer;
    encoder->color_primaries = AVCOL_PRI_BT709;
    encoder->color_trc = AVCOL_TRC_BT709;
    encoder->colorspace = AVCOL_SPC_BT709;
    encoder->color_range = AVCOL_RANGE_MPEG;
    if (format->oformat->flags & AVFMT_GLOBALHEADER)
      encoder->flags |= AV_CODEC_FLAG_GLOBAL_HEADER;
    AVDictionary *options = nullptr;
    av_dict_set(&options, "preset", "veryfast", 0);
    av_dict_set(&options, "profile", "main", 0);
    av_dict_set(&options, "level", level, 0);
    av_dict_set(&options, "crf", "18", 0);
    const int r = avcodec_open2(encoder, codec, &options);
    av_dict_free(&options);
    ok(r);
    stream = avformat_new_stream(format, nullptr);
    if (!stream)
      throw Error("OUT_OF_MEMORY");
    stream->time_base = encoder->time_base;
    ok(avcodec_parameters_from_context(stream->codecpar, encoder));
    if (!audio_recipe.is_null()) {
      audio = std::make_unique<AudioEncoder>();
      audio->open(format, audio_recipe);
    }
    ok(avio_open2(&format->pb, ("file:" + path).c_str(), AVIO_FLAG_WRITE,
                  nullptr, nullptr));
    // MP4's default1000Hz movie/edit-list clock truncates legal endpoints:
    //119/30s became190368 rather than190400 samples. Preserve frame AND PCM
    // boundaries; never weaken AAC verification or round requested content.
    const int64_t movie_scale = (static_cast<int64_t>(fps.num) /
                                 av_gcd(fps.num, 48000)) * 48000;
    if (movie_scale <= 0 || movie_scale > std::numeric_limits<int32_t>::max())
      throw Error("MUX_TIMEBASE_UNREPRESENTABLE");
    AVDictionary *mux_options = nullptr;
    av_dict_set_int(&mux_options, "movie_timescale", movie_scale, 0);
    const int mux_result = avformat_write_header(format, &mux_options);
    av_dict_free(&mux_options);
    ok(mux_result);
    frame = owned_frame_alloc();
    packet = av_packet_alloc();
    if (!frame || !packet)
      throw Error("OUT_OF_MEMORY");
    frame->format = encoder->pix_fmt;
    frame->width = w;
    frame->height = h;
    frame->color_primaries = encoder->color_primaries;
    frame->color_trc = encoder->color_trc;
    frame->colorspace = encoder->colorspace;
    frame->color_range = encoder->color_range;
    ok(av_frame_get_buffer(frame, 32));
  }
  void drain() {
    for (;;) {
      const int r = avcodec_receive_packet(encoder, packet);
      if (r == AVERROR_EOF || r == AVERROR(EAGAIN))
        return;
      ok(r);
      av_packet_rescale_ts(packet, encoder->time_base, stream->time_base);
      packet->stream_index = stream->index;
      packet->duration = av_rescale_q(1, encoder->time_base, stream->time_base);
      const int written = av_interleaved_write_frame(format, packet);
      av_packet_unref(packet);
      ok(written);
    }
  }
  void render(AVFrame *source, int64_t index, int opacity,
              const std::function<void()> &check,
              const std::function<void(AVFrame *)> &capture, const Transform2d &transform = {}, AVFrame *secondary=nullptr,int opacity_b=65536,const Transform2d &tb={},int mix=0,const LumaWipe *luma=nullptr,const PushTransition *push=nullptr,const SlideTransition *slide=nullptr,const WipeTransition *wipe=nullptr,const DipToColorTransition *dip=nullptr,const IrisWipeTransition *iris=nullptr,const ClockWipeTransition *clock=nullptr,const ZoomTransition *zoom=nullptr) {
    if(secondary && zoom)render_zoom_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*zoom,scaler,check);
    else if(secondary && clock)render_clock_wipe_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*clock,scaler,check);
    else if(secondary && iris)render_iris_wipe_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*iris,scaler,check);
    else if(secondary && dip)render_dip_to_color_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*dip,scaler,check);
    else if(secondary && wipe)render_wipe_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*wipe,scaler,check);
    else if(secondary && slide)render_slide_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*slide,scaler,check);
    else if(secondary && push)render_push_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*push,scaler,check);
    else if(secondary && luma)render_luma_wipe_frame(frame,source,secondary,opacity,opacity_b,transform,tb,*luma,scaler,check);
    else if(secondary)render_dissolve_frame(frame,source,secondary,opacity,opacity_b,transform,tb,mix,scaler,check);
    else render_opacity_frame(frame, source, opacity, scaler, check, transform);
    if(check) check();
    frame->pts = index;
    if (capture) capture(frame); // exact buffer and PTS, BEFORE encoder submission
    ok(avcodec_send_frame(encoder, frame));
    drain();
  }
  void finish() {
    ok(avcodec_send_frame(encoder, nullptr));
    drain();
    if (audio)
      audio->finish();
    ok(av_write_trailer(format));
    ok(avio_closep(&format->pb));
  }
};

bool still_image_format(const AVFormatContext *format) {
  if (!format || !format->iformat || !format->iformat->name) return false;
  const char *name = format->iformat->name;
  return std::strstr(name, "image2") || std::strstr(name, "png") ||
         std::strstr(name, "jpeg") || std::strstr(name, "mjpeg") ||
         std::strstr(name, "gif") || std::strstr(name, "webp") ||
         std::strstr(name, "apng");
}

// Still Asset clips and some demuxers decode RGB/RGBA without BT.709 tags.
// Program preview/export require YUV420P BT.709 limited (same as video path).
AVFrame *ensure_yuv420p_bt709_limited(
    AVFrame *src, std::unique_ptr<AVFrame, void (*)(AVFrame *)> &owned,
    const std::function<void()> &check) {
  if (src->format == AV_PIX_FMT_YUV420P &&
      src->color_primaries == AVCOL_PRI_BT709 &&
      src->color_trc == AVCOL_TRC_BT709 &&
      src->colorspace == AVCOL_SPC_BT709 &&
      src->color_range == AVCOL_RANGE_MPEG)
    return src;
  const int width = src->width & ~1;
  const int height = src->height & ~1;
  if (width < 2 || height < 2 || width > kMaxFrameEdge || height > kMaxFrameEdge)
    throw Error("FRAME_SIZE_LIMIT");
  owned.reset(owned_frame_alloc());
  if (!owned) throw Error("OUT_OF_MEMORY");
  owned->format = AV_PIX_FMT_YUV420P;
  owned->width = width;
  owned->height = height;
  owned->color_primaries = AVCOL_PRI_BT709;
  owned->color_trc = AVCOL_TRC_BT709;
  owned->colorspace = AVCOL_SPC_BT709;
  owned->color_range = AVCOL_RANGE_MPEG;
  ok(av_frame_get_buffer(owned.get(), 32));
  if (check) check();
  auto deleter = [](SwsContext *c) { sws_freeContext(c); };
  std::unique_ptr<SwsContext, decltype(deleter)> sws(
      sws_getContext(src->width, src->height,
                     static_cast<AVPixelFormat>(src->format), width, height,
                     AV_PIX_FMT_YUV420P, SWS_BILINEAR, nullptr, nullptr,
                     nullptr),
      deleter);
  if (!sws) throw Error("SCALER_UNAVAILABLE");
  const int *cs = sws_getCoefficients(SWS_CS_ITU709);
  // Full-range RGB (typical still) → limited-range YUV BT.709.
  ok(sws_setColorspaceDetails(sws.get(), cs, 1, cs, 0, 0, 1 << 16, 1 << 16));
  if (sws_scale(sws.get(), src->data, src->linesize, 0, src->height,
                owned->data, owned->linesize) != height)
    throw Error("SCALING_FAILED");
  if (src->best_effort_timestamp != AV_NOPTS_VALUE)
    owned->best_effort_timestamp = src->best_effort_timestamp;
  else
    owned->best_effort_timestamp = 0;
  return owned.get();
}

// Still Asset clips may not match the program canvas. Place the normalized
// still onto an opaque-black YUV420P BT.709 limited canvas (proportional fit,
// centered) so render_opacity_frame sees canvas-sized BT.709 frames.
AVFrame *fit_yuv420p_into_canvas(
    AVFrame *src, int canvas_w, int canvas_h,
    std::unique_ptr<AVFrame, void (*)(AVFrame *)> &owned,
    const std::function<void()> &check) {
  if (canvas_w < 2 || canvas_h < 2 || canvas_w > kMaxFrameEdge ||
      canvas_h > kMaxFrameEdge || (canvas_w & 1) || (canvas_h & 1))
    throw Error("FRAME_SIZE_LIMIT");
  if (src->format != AV_PIX_FMT_YUV420P)
    throw Error("PREVIEW_PIXEL_FORMAT_UNSUPPORTED");
  if (src->width == canvas_w && src->height == canvas_h &&
      src->color_primaries == AVCOL_PRI_BT709 &&
      src->color_trc == AVCOL_TRC_BT709 &&
      src->colorspace == AVCOL_SPC_BT709 &&
      src->color_range == AVCOL_RANGE_MPEG)
    return src;
  const double sx = static_cast<double>(canvas_w) / src->width;
  const double sy = static_cast<double>(canvas_h) / src->height;
  const double scale = sx < sy ? sx : sy;
  int fit_w = static_cast<int>(src->width * scale) & ~1;
  int fit_h = static_cast<int>(src->height * scale) & ~1;
  if (fit_w < 2) fit_w = 2;
  if (fit_h < 2) fit_h = 2;
  if (fit_w > canvas_w) fit_w = canvas_w & ~1;
  if (fit_h > canvas_h) fit_h = canvas_h & ~1;
  const int off_x = ((canvas_w - fit_w) / 2) & ~1;
  const int off_y = ((canvas_h - fit_h) / 2) & ~1;
  owned.reset(owned_frame_alloc());
  if (!owned) throw Error("OUT_OF_MEMORY");
  owned->format = AV_PIX_FMT_YUV420P;
  owned->width = canvas_w;
  owned->height = canvas_h;
  owned->color_primaries = AVCOL_PRI_BT709;
  owned->color_trc = AVCOL_TRC_BT709;
  owned->colorspace = AVCOL_SPC_BT709;
  owned->color_range = AVCOL_RANGE_MPEG;
  ok(av_frame_get_buffer(owned.get(), 32));
  // Limited-range black.
  for (int y = 0; y < canvas_h; ++y)
    std::memset(owned->data[0] + y * owned->linesize[0], 16, canvas_w);
  for (int y = 0; y < canvas_h / 2; ++y) {
    std::memset(owned->data[1] + y * owned->linesize[1], 128, canvas_w / 2);
    std::memset(owned->data[2] + y * owned->linesize[2], 128, canvas_w / 2);
  }
  if (check) check();
  auto deleter = [](SwsContext *c) { sws_freeContext(c); };
  std::unique_ptr<SwsContext, decltype(deleter)> sws(
      sws_getContext(src->width, src->height, AV_PIX_FMT_YUV420P, fit_w, fit_h,
                     AV_PIX_FMT_YUV420P, SWS_BILINEAR, nullptr, nullptr,
                     nullptr),
      deleter);
  if (!sws) throw Error("SCALER_UNAVAILABLE");
  const int *cs = sws_getCoefficients(SWS_CS_ITU709);
  ok(sws_setColorspaceDetails(sws.get(), cs, 0, cs, 0, 0, 1 << 16, 1 << 16));
  // Temporary fitted plane, then copy into canvas at offset.
  std::unique_ptr<AVFrame, void (*)(AVFrame *)> fitted(owned_frame_alloc(),
                                                      [](AVFrame *p) {
                                                        owned_frame_free(&p);
                                                      });
  if (!fitted) throw Error("OUT_OF_MEMORY");
  fitted->format = AV_PIX_FMT_YUV420P;
  fitted->width = fit_w;
  fitted->height = fit_h;
  ok(av_frame_get_buffer(fitted.get(), 32));
  if (sws_scale(sws.get(), src->data, src->linesize, 0, src->height,
                fitted->data, fitted->linesize) != fit_h)
    throw Error("SCALING_FAILED");
  for (int y = 0; y < fit_h; ++y) {
    std::memcpy(owned->data[0] + (off_y + y) * owned->linesize[0] + off_x,
                fitted->data[0] + y * fitted->linesize[0], fit_w);
  }
  for (int y = 0; y < fit_h / 2; ++y) {
    std::memcpy(owned->data[1] + (off_y / 2 + y) * owned->linesize[1] + off_x / 2,
                fitted->data[1] + y * fitted->linesize[1], fit_w / 2);
    std::memcpy(owned->data[2] + (off_y / 2 + y) * owned->linesize[2] + off_x / 2,
                fitted->data[2] + y * fitted->linesize[2], fit_w / 2);
  }
  owned->best_effort_timestamp =
      src->best_effort_timestamp == AV_NOPTS_VALUE ? 0
                                                   : src->best_effort_timestamp;
  return owned.get();
}

int64_t target_ticks(const J &source, int64_t frame, AVRational output_tb,
                     AVStream *stream) {
  if (stream->start_time == AV_NOPTS_VALUE)
    throw Error("STREAM_TIMESTAMP_METADATA_UNAVAILABLE");
  keys(source, {"n", "d"});
  if (!source["n"].is_string())
    throw Error("RECIPE_TYPE");
  const auto str = source["n"].get<std::string>();
  if (str.empty() || str.size() > 19 ||
      str.find_first_not_of("0123456789") != std::string::npos)
    throw Error("RECIPE_RANGE");
  const auto n = std::stoll(str);
  const auto d = integer(source, "d", 1, 1000000000);
  if (stream->time_base.num <= 0 || stream->time_base.den <= 0)
    throw Error("INVALID_TIME_BASE");
  const __int128 num = (static_cast<__int128>(n) * output_tb.den +
                        static_cast<__int128>(frame) * output_tb.num * d) *
                       stream->time_base.den;
  const __int128 den =
      static_cast<__int128>(d) * output_tb.den * stream->time_base.num;
  const __int128 ticks =
      num / den +
      (stream->start_time == AV_NOPTS_VALUE ? 0 : stream->start_time);
  if (ticks > std::numeric_limits<int64_t>::max() ||
      ticks < std::numeric_limits<int64_t>::min())
    throw Error("TIME_OVERFLOW");
  return static_cast<int64_t>(ticks);
}
struct RgbaPreview {
  int width, height;
  std::vector<uint8_t> pixels;
};
// Program/source preview returns the composed frame's own size (up to
// FRAME_SIZE_LIMIT kMaxFrameEdge). Optional max_long_edge keeps rgba128-pts-v1 proxy.
RgbaPreview preview_pixels(AVFrame *frame, int max_long_edge = 0) {
  if (frame->width < 1 || frame->height < 1 || frame->width > kMaxFrameEdge ||
      frame->height > kMaxFrameEdge)
    throw Error("FRAME_SIZE_LIMIT");
  if (frame->format != AV_PIX_FMT_YUV420P)
    throw Error("PREVIEW_PIXEL_FORMAT_UNSUPPORTED");
  if (frame->color_primaries != AVCOL_PRI_BT709 ||
      frame->color_trc != AVCOL_TRC_BT709 ||
      frame->colorspace != AVCOL_SPC_BT709 ||
      frame->color_range != AVCOL_RANGE_MPEG)
    throw Error("COLOR_POLICY_REQUIRED");
  const int longest = std::max(frame->width, frame->height);
  const int width =
      (max_long_edge > 0 && longest > max_long_edge)
          ? std::max(1, frame->width * max_long_edge / longest)
          : frame->width;
  const int height =
      (max_long_edge > 0 && longest > max_long_edge)
          ? std::max(1, frame->height * max_long_edge / longest)
          : frame->height;
  std::unique_ptr<SwsContext, decltype(&sws_freeContext)> sws(
      sws_getContext(frame->width, frame->height,
                     static_cast<AVPixelFormat>(frame->format), width, height,
                     AV_PIX_FMT_RGBA, SWS_BILINEAR, nullptr, nullptr, nullptr),
      sws_freeContext);
  if (!sws)
    throw Error("SCALER_UNAVAILABLE");
  const auto *coeff = sws_getCoefficients(SWS_CS_ITU709);
  ok(sws_setColorspaceDetails(sws.get(), coeff, 0, coeff, 1, 0, 1 << 16,
                              1 << 16));
  // swscale SIMD may write past the logical width; tight width*4 buffers
  // heap-corrupt on some small still sizes (repro: 24/26/28/40/42/44/…).
  // Use an aligned padded stride, then pack tightly for the Dart ABI.
  const int dst_stride = FFALIGN(width * 4, 32);
  std::vector<uint8_t> padded(
      static_cast<size_t>(dst_stride) * static_cast<size_t>(height) +
      AV_INPUT_BUFFER_PADDING_SIZE);
  uint8_t *dst[] = {padded.data(), nullptr, nullptr, nullptr};
  const int stride[] = {dst_stride, 0, 0, 0};
  if (sws_scale(sws.get(), frame->data, frame->linesize, 0, frame->height, dst,
                stride) != height)
    throw Error("SCALE_INCOMPLETE");
  std::vector<uint8_t> rgba(static_cast<size_t>(width) * height * 4);
  for (int y = 0; y < height; ++y) {
    std::memcpy(rgba.data() + static_cast<size_t>(y) * width * 4,
                padded.data() + static_cast<size_t>(y) * dst_stride,
                static_cast<size_t>(width) * 4);
  }
  return {width, height, std::move(rgba)};
}
// Source thumbnail, optionally consuming the shared static opacity node. Real container
// index seek + decoder flush + PTS floor; sequential mode is an independent
// decoded reference path used by qualification, never a fake seek result.
AVFrame *prepare_preview_frame(Input &in,const J &recipe) {
  if(!recipe["path"].is_string()||!recipe["indexed"].is_boolean())throw Error("RECIPE_TYPE");
  in.open(recipe["path"].get<std::string>());
  in.prepare();
  auto *stream = in.format->streams[in.video];
  int videos = 0;
  for (unsigned i = 0; i < in.format->nb_streams; ++i)
    if (in.format->streams[i]->codecpar->codec_type == AVMEDIA_TYPE_VIDEO)
      ++videos;
  if (videos != 1)
    throw Error("MULTI_VIDEO_STREAM_PREVIEW_UNSUPPORTED");
  if (in.decoder->width > kMaxFrameEdge || in.decoder->height > kMaxFrameEdge)
    throw Error("FRAME_SIZE_LIMIT");
  // Still image Asset: static 1x domain — decode the only frame; no index seek /
  // start_time metadata required (png_pipe often has AV_NOPTS_VALUE).
  if (still_image_format(in.format)) {
    if (stream->start_time == AV_NOPTS_VALUE)
      stream->start_time = 0;
    in.current = in.decode();
    if (!in.current)
      throw Error("EMPTY_VIDEO");
    if (in.current->best_effort_timestamp == AV_NOPTS_VALUE)
      in.current->best_effort_timestamp = 0;
    in.next = in.decode();
    return in.current;
  }
  const auto target = target_ticks(recipe["time"], 0, AVRational{1, 1}, stream);
  if (recipe["indexed"].get<bool>()) {
    const int r = avformat_seek_file(in.format, in.video,
                                     std::numeric_limits<int64_t>::min(),
                                     target, target, AVSEEK_FLAG_BACKWARD);
    if (r < 0)
      throw Error("SEEK_UNAVAILABLE");
    avcodec_flush_buffers(in.decoder);
    in.drained = false;
    in.current = in.decode();
    if (!in.current)
      throw Error("SOURCE_AFTER_LAST_FRAME");
    in.next = in.decode();
  }
  return in.at(target);
}
J preview(Engine &engine, const J &recipe) {
  auto previewBase=recipe;previewBase.erase("opacityQ16");previewBase.erase("transform2d");previewBase.erase("rasterEffects");previewBase.erase("secondary");previewBase.erase("mixQ16");previewBase.erase("lumaWipe");previewBase.erase("push");previewBase.erase("slide");previewBase.erase("wipe");previewBase.erase("dipToColor");previewBase.erase("irisWipe");previewBase.erase("clockWipe");previewBase.erase("zoom");
  keys(previewBase,{"path","time","indexed"});
  const auto transform=transform2d(recipe);
  if (!recipe["path"].is_string() || !recipe["indexed"].is_boolean())
    throw Error("RECIPE_TYPE");
  Input in;
  const auto epoch = engine.epoch.load();
  in.check = [&engine, epoch] {
    if (engine.epoch.load() != epoch)
      throw Error("CANCELED");
  };
  AVFrame *frame=prepare_preview_frame(in,recipe);
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> normalized(nullptr,[](AVFrame *p){owned_frame_free(&p);});
  frame = ensure_yuv420p_bt709_limited(frame, normalized, in.check);
  auto *stream=in.format->streams[in.video];
  Input other;other.check=in.check;
  AVFrame *second=nullptr;
  Transform2d second_transform;
  int second_opacity=65536,mix=0;
  LumaWipe preview_luma;
  bool preview_is_luma=false;
  PushTransition preview_push;
  bool preview_is_push=false;
  SlideTransition preview_slide;
  bool preview_is_slide=false;
  WipeTransition preview_wipe;
  bool preview_is_wipe=false;
  DipToColorTransition preview_dip;
  bool preview_is_dip=false;
  IrisWipeTransition preview_iris;
  bool preview_is_iris=false;
  ClockWipeTransition preview_clock;
  bool preview_is_clock=false;
  ZoomTransition preview_zoom;
  bool preview_is_zoom=false;
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> second_normalized(nullptr,[](AVFrame *p){owned_frame_free(&p);});
  if(recipe.contains("secondary")){
    auto base=recipe["secondary"];base.erase("opacityQ16");base.erase("transform2d");base.erase("rasterEffects");keys(base,{"path","time","indexed"});
    second_transform=transform2d(recipe["secondary"]);
    second_opacity=recipe["secondary"].contains("opacityQ16")?integer(recipe["secondary"],"opacityQ16",0,65536):65536;
    if(recipe.contains("zoom")){
      if(recipe.contains("mixQ16")||recipe.contains("lumaWipe")||recipe.contains("push")||recipe.contains("slide")||recipe.contains("wipe")||recipe.contains("dipToColor")||recipe.contains("irisWipe")||recipe.contains("clockWipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_zoom=parse_zoom_transition(recipe["zoom"]);
      preview_is_zoom=true;
    } else if(recipe.contains("clockWipe")){
      if(recipe.contains("mixQ16")||recipe.contains("lumaWipe")||recipe.contains("push")||recipe.contains("slide")||recipe.contains("wipe")||recipe.contains("dipToColor")||recipe.contains("irisWipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_clock=parse_clock_wipe_transition(recipe["clockWipe"]);
      preview_is_clock=true;
    } else if(recipe.contains("irisWipe")){
      if(recipe.contains("mixQ16")||recipe.contains("lumaWipe")||recipe.contains("push")||recipe.contains("slide")||recipe.contains("wipe")||recipe.contains("dipToColor"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_iris=parse_iris_wipe_transition(recipe["irisWipe"]);
      preview_is_iris=true;
    } else if(recipe.contains("dipToColor")){
      if(recipe.contains("mixQ16")||recipe.contains("lumaWipe")||recipe.contains("push")||recipe.contains("slide")||recipe.contains("wipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_dip=parse_dip_to_color_transition(recipe["dipToColor"]);
      preview_is_dip=true;
    } else if(recipe.contains("wipe")){
      if(recipe.contains("mixQ16")||recipe.contains("lumaWipe")||recipe.contains("push")||recipe.contains("slide"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_wipe=parse_wipe_transition(recipe["wipe"]);
      preview_is_wipe=true;
    } else if(recipe.contains("slide")){
      if(recipe.contains("mixQ16")||recipe.contains("lumaWipe")||recipe.contains("push"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_slide=parse_slide_transition(recipe["slide"]);
      preview_is_slide=true;
    } else if(recipe.contains("push")){
      if(recipe.contains("mixQ16")||recipe.contains("lumaWipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_push=parse_push_transition(recipe["push"]);
      preview_is_push=true;
    } else if(recipe.contains("lumaWipe")){
      if(recipe.contains("mixQ16"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_luma=parse_luma_wipe(recipe["lumaWipe"]);
      preview_is_luma=true;
    } else {
      mix=integer(recipe,"mixQ16",0,65536);
    }
    second=prepare_preview_frame(other,recipe["secondary"]);
    second = ensure_yuv420p_bt709_limited(second, second_normalized, in.check);
  } else if(recipe.contains("mixQ16")||recipe.contains("lumaWipe")||recipe.contains("push")||recipe.contains("slide")||recipe.contains("wipe")||recipe.contains("dipToColor")||recipe.contains("irisWipe")||recipe.contains("clockWipe")||recipe.contains("zoom"))throw Error("DISSOLVE_RECIPE_FIELDS");
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> effected(nullptr,[](AVFrame *p){owned_frame_free(&p);});
  if(recipe.contains("opacityQ16") || !transform.identity() || second) {
    const int opacity=recipe.contains("opacityQ16")?integer(recipe,"opacityQ16",0,65536):65536;
    effected.reset(owned_frame_alloc());
    if(!effected) throw Error("ALLOCATION_FAILED");
    effected->format=AV_PIX_FMT_YUV420P;effected->width=frame->width;effected->height=frame->height;
    ok(av_frame_copy_props(effected.get(),frame));ok(av_frame_get_buffer(effected.get(),32));
    SwsContext *scaler=nullptr;
    try {if(second && preview_is_zoom)render_zoom_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_zoom,scaler,in.check);else if(second && preview_is_clock)render_clock_wipe_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_clock,scaler,in.check);else if(second && preview_is_iris)render_iris_wipe_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_iris,scaler,in.check);else if(second && preview_is_dip)render_dip_to_color_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_dip,scaler,in.check);else if(second && preview_is_wipe)render_wipe_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_wipe,scaler,in.check);else if(second && preview_is_slide)render_slide_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_slide,scaler,in.check);else if(second && preview_is_push)render_push_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_push,scaler,in.check);else if(second && preview_is_luma)render_luma_wipe_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,preview_luma,scaler,in.check);else if(second)render_dissolve_frame(effected.get(),frame,second,opacity,second_opacity,transform,second_transform,mix,scaler,in.check);else render_opacity_frame(effected.get(),frame,opacity,scaler,in.check,transform);}
    catch(...) {sws_freeContext(scaler);throw;}
    sws_freeContext(scaler);
    frame=effected.get();
  }
  auto pixels = preview_pixels(frame);
  in.check();
  int64_t frame_pts = 0;
  int64_t start_pts = stream->start_time == AV_NOPTS_VALUE ? 0 : stream->start_time;
  if (still_image_format(in.format)) {
    frame_pts = frame->best_effort_timestamp == AV_NOPTS_VALUE
                    ? 0
                    : frame->best_effort_timestamp;
  } else {
    frame_pts = in.pts(frame);
  }
  // image2/png_pipe may leave time_base 0/0; SourcePreviewFrame requires > 0.
  const int tb_n = stream->time_base.num > 0 ? stream->time_base.num : 1;
  const int tb_d = stream->time_base.den > 0 ? stream->time_base.den : 1;
  return J{{"width", pixels.width},
           {"height", pixels.height},
           {"rgba", pixels.pixels},
           {"pts", std::to_string(frame_pts)},
           {"startPts", std::to_string(start_pts)},
           {"timeBase",
            {{"n", std::to_string(tb_n)},
             {"d", tb_d}}},
           {"packetsRead", in.packets},
           {"indexed", recipe["indexed"]}};
}
J preview_layer_coverage(Engine &engine, const J &recipe) {
  if (recipe.contains("opacityQ16"))
    throw Error("RECIPE_TYPE");
  auto previewBase = recipe;
  previewBase.erase("transform2d");
  previewBase.erase("rasterEffects");
  previewBase.erase("secondary");
  previewBase.erase("mixQ16");
  previewBase.erase("lumaWipe");
  previewBase.erase("push");
  previewBase.erase("slide");
  previewBase.erase("wipe");
  previewBase.erase("dipToColor");
  previewBase.erase("irisWipe");
  previewBase.erase("clockWipe");
  previewBase.erase("zoom");
  keys(previewBase, {"path", "time", "indexed"});
  const auto transform = transform2d(recipe);
  if (!recipe["path"].is_string() || !recipe["indexed"].is_boolean())
    throw Error("RECIPE_TYPE");
  Input in;
  const auto epoch = engine.epoch.load();
  in.check = [&engine, epoch] {
    if (engine.epoch.load() != epoch)
      throw Error("CANCELED");
  };
  AVFrame *frame = prepare_preview_frame(in, recipe);
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> normalized(nullptr, [](AVFrame *p) { owned_frame_free(&p); });
  frame = ensure_yuv420p_bt709_limited(frame, normalized, in.check);
  auto *stream = in.format->streams[in.video];
  Input other;
  other.check = in.check;
  AVFrame *second = nullptr;
  Transform2d second_transform;
  int second_opacity = 65536, mix = 0;
  LumaWipe preview_luma;
  bool preview_is_luma = false;
  PushTransition preview_push;
  bool preview_is_push = false;
  SlideTransition preview_slide;
  bool preview_is_slide = false;
  WipeTransition preview_wipe;
  bool preview_is_wipe = false;
  DipToColorTransition preview_dip;
  bool preview_is_dip = false;
  IrisWipeTransition preview_iris;
  bool preview_is_iris = false;
  ClockWipeTransition preview_clock;
  bool preview_is_clock = false;
  ZoomTransition preview_zoom;
  bool preview_is_zoom = false;
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> second_normalized(nullptr, [](AVFrame *p) { owned_frame_free(&p); });
  if (recipe.contains("secondary")) {
    auto base = recipe["secondary"];
    base.erase("opacityQ16");
    base.erase("transform2d");
    base.erase("rasterEffects");
    keys(base, {"path", "time", "indexed"});
    second_transform = transform2d(recipe["secondary"]);
    second_opacity = recipe["secondary"].contains("opacityQ16")
                         ? integer(recipe["secondary"], "opacityQ16", 0, 65536)
                         : 65536;
    if (recipe.contains("zoom")) {
      if (recipe.contains("mixQ16") || recipe.contains("lumaWipe") || recipe.contains("push") || recipe.contains("slide") || recipe.contains("wipe") || recipe.contains("dipToColor") || recipe.contains("irisWipe") || recipe.contains("clockWipe"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_zoom = parse_zoom_transition(recipe["zoom"]);
      preview_is_zoom = true;
    } else if (recipe.contains("clockWipe")) {
      if (recipe.contains("mixQ16") || recipe.contains("lumaWipe") || recipe.contains("push") || recipe.contains("slide") || recipe.contains("wipe") || recipe.contains("dipToColor") || recipe.contains("irisWipe"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_clock = parse_clock_wipe_transition(recipe["clockWipe"]);
      preview_is_clock = true;
    } else if (recipe.contains("irisWipe")) {
      if (recipe.contains("mixQ16") || recipe.contains("lumaWipe") || recipe.contains("push") || recipe.contains("slide") || recipe.contains("wipe") || recipe.contains("dipToColor"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_iris = parse_iris_wipe_transition(recipe["irisWipe"]);
      preview_is_iris = true;
    } else if (recipe.contains("dipToColor")) {
      if (recipe.contains("mixQ16") || recipe.contains("lumaWipe") || recipe.contains("push") || recipe.contains("slide") || recipe.contains("wipe"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_dip = parse_dip_to_color_transition(recipe["dipToColor"]);
      preview_is_dip = true;
    } else if (recipe.contains("wipe")) {
      if (recipe.contains("mixQ16") || recipe.contains("lumaWipe") || recipe.contains("push") || recipe.contains("slide"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_wipe = parse_wipe_transition(recipe["wipe"]);
      preview_is_wipe = true;
    } else if (recipe.contains("slide")) {
      if (recipe.contains("mixQ16") || recipe.contains("lumaWipe") || recipe.contains("push"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_slide = parse_slide_transition(recipe["slide"]);
      preview_is_slide = true;
    } else if (recipe.contains("push")) {
      if (recipe.contains("mixQ16") || recipe.contains("lumaWipe"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_push = parse_push_transition(recipe["push"]);
      preview_is_push = true;
    } else if (recipe.contains("lumaWipe")) {
      if (recipe.contains("mixQ16"))
        throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
      preview_luma = parse_luma_wipe(recipe["lumaWipe"]);
      preview_is_luma = true;
    } else {
      mix = integer(recipe, "mixQ16", 0, 65536);
    }
    second = prepare_preview_frame(other, recipe["secondary"]);
    second = ensure_yuv420p_bt709_limited(second, second_normalized, in.check);
  } else if (recipe.contains("mixQ16") || recipe.contains("lumaWipe") || recipe.contains("push") || recipe.contains("slide") || recipe.contains("wipe") || recipe.contains("dipToColor") || recipe.contains("irisWipe") || recipe.contains("clockWipe") || recipe.contains("zoom")) {
    throw Error("DISSOLVE_RECIPE_FIELDS");
  }

  int64_t frame_pts = 0;
  int64_t start_pts = stream->start_time == AV_NOPTS_VALUE ? 0 : stream->start_time;
  if (still_image_format(in.format)) {
    frame_pts = frame->best_effort_timestamp == AV_NOPTS_VALUE ? 0 : frame->best_effort_timestamp;
  } else {
    frame_pts = in.pts(frame);
  }
  const int tb_n = stream->time_base.num > 0 ? stream->time_base.num : 1;
  const int tb_d = stream->time_base.den > 0 ? stream->time_base.den : 1;

  if (second) {
    // Bottom-track transition: opaque C = 255 via existing transition + preview_pixels.
    std::unique_ptr<AVFrame, void(*)(AVFrame*)> effected(owned_frame_alloc(), [](AVFrame *p) { owned_frame_free(&p); });
    if (!effected) throw Error("ALLOCATION_FAILED");
    effected->format = AV_PIX_FMT_YUV420P;
    effected->width = frame->width;
    effected->height = frame->height;
    ok(av_frame_copy_props(effected.get(), frame));
    ok(av_frame_get_buffer(effected.get(), 32));
    SwsContext *scaler = nullptr;
    try {
      if (preview_is_zoom) render_zoom_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_zoom, scaler, in.check);
      else if (preview_is_clock) render_clock_wipe_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_clock, scaler, in.check);
      else if (preview_is_iris) render_iris_wipe_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_iris, scaler, in.check);
      else if (preview_is_dip) render_dip_to_color_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_dip, scaler, in.check);
      else if (preview_is_wipe) render_wipe_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_wipe, scaler, in.check);
      else if (preview_is_slide) render_slide_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_slide, scaler, in.check);
      else if (preview_is_push) render_push_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_push, scaler, in.check);
      else if (preview_is_luma) render_luma_wipe_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, preview_luma, scaler, in.check);
      else render_dissolve_frame(effected.get(), frame, second, 65536, second_opacity, transform, second_transform, mix, scaler, in.check);
    } catch (...) {
      sws_freeContext(scaler);
      throw;
    }
    sws_freeContext(scaler);
    auto pixels = preview_pixels(effected.get());
    in.check();
    return J{{"width", pixels.width},
             {"height", pixels.height},
             {"rgba", pixels.pixels},
             {"pts", std::to_string(frame_pts)},
             {"startPts", std::to_string(start_pts)},
             {"timeBase", {{"n", std::to_string(tb_n)}, {"d", tb_d}}},
             {"packetsRead", in.packets},
             {"indexed", recipe["indexed"]}};
  }

  if (transform.identity()) {
    // Identity layer: C = 255 and RGB byte-identical to sm_preview.
    auto pixels = preview_pixels(frame);
    in.check();
    return J{{"width", pixels.width},
             {"height", pixels.height},
             {"rgba", pixels.pixels},
             {"pts", std::to_string(frame_pts)},
             {"startPts", std::to_string(start_pts)},
             {"timeBase", {{"n", std::to_string(tb_n)}, {"d", tb_d}}},
             {"packetsRead", in.packets},
             {"indexed", recipe["indexed"]}};
  }

  // Non-identity transform2d / crop / raster: output straight encoded RGB + coverage C.
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> dummy_dst(owned_frame_alloc(), [](AVFrame *p) { owned_frame_free(&p); });
  if (!dummy_dst) throw Error("ALLOCATION_FAILED");
  dummy_dst->format = AV_PIX_FMT_YUV420P;
  dummy_dst->width = frame->width;
  dummy_dst->height = frame->height;
  std::vector<uint8_t> layer_rgba;
  SwsContext *scaler = nullptr;
  try {
    render_opacity_frame(dummy_dst.get(), frame, 65536, scaler, in.check, transform, nullptr, &layer_rgba);
  } catch (...) {
    sws_freeContext(scaler);
    throw;
  }
  sws_freeContext(scaler);
  in.check();
  return J{{"width", frame->width},
           {"height", frame->height},
           {"rgba", layer_rgba},
           {"pts", std::to_string(frame_pts)},
           {"startPts", std::to_string(start_pts)},
           {"timeBase", {{"n", std::to_string(tb_n)}, {"d", tb_d}}},
           {"packetsRead", in.packets},
           {"indexed", recipe["indexed"]}};
}
J compose_video_track_stack(const J &recipe) {
  keys(recipe, {"width", "height", "layers"});
  const int width = static_cast<int>(integer(recipe, "width", 1, kMaxFrameEdge));
  const int height = static_cast<int>(integer(recipe, "height", 1, kMaxFrameEdge));
  if (!recipe["layers"].is_array())
    throw Error("RECIPE_TYPE");
  const size_t pixel_count = static_cast<size_t>(width) * static_cast<size_t>(height);
  const size_t expected_bytes = pixel_count * 4;

  std::array<float, 256> linear_lut{};
  for (int i = 0; i < 256; ++i) {
    const float encoded = i / 255.0f;
    linear_lut[i] = encoded < .081f
                        ? encoded / 4.5f
                        : std::pow((encoded + .099f) / 1.099f, 1.f / .45f);
  }
  auto encode = [](float linear) -> uint8_t {
    const float l = std::clamp(linear, 0.f, 1.f);
    const float v = l < .018f ? 4.5f * l : 1.099f * std::pow(l, .45f) - .099f;
    return static_cast<uint8_t>(std::clamp(std::lround(v * 255.f), 0L, 255L));
  };

  std::vector<float> acc(pixel_count * 3, 0.0f);
  std::vector<uint8_t> layer_bytes(expected_bytes);

  for (const auto &layer : recipe["layers"]) {
    if (!layer.is_object())
      throw Error("RECIPE_TYPE");
    keys(layer, {"rgbaPath", "opacityQ16"});
    if (!layer["rgbaPath"].is_string())
      throw Error("RECIPE_TYPE");
    const int opacity_q16 = static_cast<int>(integer(layer, "opacityQ16", 0, 65536));
    const std::string rgba_path = layer["rgbaPath"].get<std::string>();
    std::ifstream in(rgba_path, std::ios::binary | std::ios::ate);
    if (!in)
      throw Error("LOCAL_FILE_REQUIRED");
    const auto file_size = in.tellg();
    if (file_size < 0 || static_cast<size_t>(file_size) != expected_bytes)
      throw Error("S5_TRACK_STACK_SIZE_MISMATCH");
    in.seekg(0, std::ios::beg);
    in.read(reinterpret_cast<char *>(layer_bytes.data()),
            static_cast<std::streamsize>(expected_bytes));
    if (static_cast<size_t>(in.gcount()) != expected_bytes)
      throw Error("S5_TRACK_STACK_SIZE_MISMATCH");

    if (opacity_q16 <= 0)
      continue;
    const float opacity = static_cast<float>(opacity_q16) / 65536.0f;
    for (size_t p = 0; p < pixel_count; ++p) {
      const size_t bi = p * 4;
      const uint8_t c = layer_bytes[bi + 3];
      if (c == 0)
        continue;
      const float a = (static_cast<float>(c) / 255.0f) * opacity;
      if (a <= 0.0f)
        continue;
      const float inv_a = 1.0f - a;
      const size_t ai = p * 3;
      acc[ai] = linear_lut[layer_bytes[bi]] * a + acc[ai] * inv_a;
      acc[ai + 1] = linear_lut[layer_bytes[bi + 1]] * a + acc[ai + 1] * inv_a;
      acc[ai + 2] = linear_lut[layer_bytes[bi + 2]] * a + acc[ai + 2] * inv_a;
    }
  }

  std::vector<uint8_t> out(expected_bytes);
  for (size_t p = 0; p < pixel_count; ++p) {
    const size_t bi = p * 4;
    const size_t ai = p * 3;
    out[bi] = encode(acc[ai]);
    out[bi + 1] = encode(acc[ai + 1]);
    out[bi + 2] = encode(acc[ai + 2]);
    out[bi + 3] = 255;
  }
  return J{{"width", width}, {"height", height}, {"rgba", out}};
}
J render(Engine &engine, const J &recipe) {
  auto contract=recipe;contract.erase("captureFrames");
  if (recipe.contains("audio"))
    keys(contract, {"outputPath", "width", "height", "fps", "frameCount",
                  "segments", "audio"});
  else
    keys(contract,
         {"outputPath", "width", "height", "fps", "frameCount", "segments"});
  const auto w = integer(recipe, "width", 2, kMaxFrameEdge),
             h = integer(recipe, "height", 2, kMaxFrameEdge);
  if (w % 2 || h % 2)
    throw Error("INVALID_CANVAS");
  keys(recipe["fps"], {"n", "d"});
  const AVRational fps{static_cast<int>(integer(recipe["fps"], "n", 1, 120000)),
                       static_cast<int>(integer(recipe["fps"], "d", 1, 10000))};
  if (av_q2d(fps) > 120)
    throw Error("FRAME_RATE_LIMIT");
  // Our pre-encode gate (was Level~4 MaxFS 8192 / MaxMBPS 245760). Raised so
  // width and height can each reach schema 8192. Not an FFmpeg/libx264 hard
  // limit; encoder may still refuse extreme sizes and that remains honest failure.
  const int64_t macroblocks = ((w + 15) / 16) * ((h + 15) / 16);
  if (macroblocks > kMaxEncoderMacroblocks ||
      macroblocks * fps.num > kMaxEncoderMacroblockRate * fps.den)
    throw Error("ENCODER_LEVEL_LIMIT");
  const auto count = integer(recipe, "frameCount", 1, 120000);
  const auto &segments = recipe["segments"];
  if (!segments.is_array() || segments.size() > 10000)
    throw Error("SEGMENT_LIMIT");
  std::vector<Transform2d> right_transforms;
  std::vector<Transform2d> transforms;transforms.reserve(segments.size());
  std::vector<std::vector<Transform2d>> transform_schedules;
  std::vector<std::vector<Transform2d>> right_transform_schedules;
  int64_t last_end = 0;
  for (const auto &segment : segments) {
    auto base=segment;base.erase("opacityQ16");base.erase("opacityFramesQ16");base.erase("transform2d");base.erase("transformFrames");base.erase("rasterEffects");base.erase("rasterEffectsFrames");base.erase("secondary");base.erase("mixFramesQ16");base.erase("lumaWipe");base.erase("push");base.erase("slide");base.erase("wipe");base.erase("dipToColor");base.erase("irisWipe");base.erase("clockWipe");base.erase("zoom");
    keys(base,{"path", "startFrame", "frameCount", "sourceStart", "streamIndex"});
    transforms.push_back(transform2d(segment));
    if(segment.contains("opacityQ16")) integer(segment,"opacityQ16",0,65536);
    const auto begin = integer(segment, "startFrame", 0, count - 1),
               length = integer(segment, "frameCount", 1, count);
    if(segment.contains("opacityFramesQ16")){
      const auto &values=segment["opacityFramesQ16"];
      if(segment.contains("opacityQ16") || !values.is_array() || values.size()!=static_cast<size_t>(length))throw Error("OPACITY_SCHEDULE_RANGE");
      for(const auto &v:values)if(!v.is_number_integer() || v<0 || v>65536)throw Error("OPACITY_RANGE");
    }
    Transform2d rt;
    if(segment.contains("secondary")){
      const auto &right=segment["secondary"];auto rb=right;rb.erase("transform2d");rb.erase("transformFrames");rb.erase("rasterEffects");rb.erase("rasterEffectsFrames");rb.erase("opacityQ16");rb.erase("opacityFramesQ16");keys(rb,{"path","sourceStart","streamIndex"});
      rt=transform2d(right);integer(right,"streamIndex",0,63);local_file(right.at("path").get<std::string>());
      if(right.contains("opacityQ16"))integer(right,"opacityQ16",0,65536);
      if(right.contains("opacityFramesQ16")){
        const auto &v=right["opacityFramesQ16"];if(right.contains("opacityQ16")||!v.is_array()||v.size()!=static_cast<size_t>(length))throw Error("OPACITY_SCHEDULE_RANGE");
        for(const auto &x:v)if(!x.is_number_integer()||x<0||x>65536)throw Error("OPACITY_RANGE");
      }
      if(segment.contains("zoom")){
        if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe")||segment.contains("push")||segment.contains("slide")||segment.contains("wipe")||segment.contains("dipToColor")||segment.contains("irisWipe")||segment.contains("clockWipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &zm=segment["zoom"];
        if(!zm.is_object()||!zm.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=zm["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_zoom_transition(zm,&x);
      } else if(segment.contains("clockWipe")){
        if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe")||segment.contains("push")||segment.contains("slide")||segment.contains("wipe")||segment.contains("dipToColor")||segment.contains("irisWipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &cw=segment["clockWipe"];
        if(!cw.is_object()||!cw.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=cw["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_clock_wipe_transition(cw,&x);
      } else if(segment.contains("irisWipe")){
        if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe")||segment.contains("push")||segment.contains("slide")||segment.contains("wipe")||segment.contains("dipToColor"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &iw=segment["irisWipe"];
        if(!iw.is_object()||!iw.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=iw["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_iris_wipe_transition(iw,&x);
      } else if(segment.contains("dipToColor")){
        if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe")||segment.contains("push")||segment.contains("slide")||segment.contains("wipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &dw=segment["dipToColor"];
        if(!dw.is_object()||!dw.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=dw["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_dip_to_color_transition(dw,&x);
      } else if(segment.contains("wipe")){
        if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe")||segment.contains("push")||segment.contains("slide"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &ww=segment["wipe"];
        if(!ww.is_object()||!ww.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=ww["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_wipe_transition(ww,&x);
      } else if(segment.contains("slide")){
        if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe")||segment.contains("push"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &sw=segment["slide"];
        if(!sw.is_object()||!sw.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=sw["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_slide_transition(sw,&x);
      } else if(segment.contains("push")){
        if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &pw=segment["push"];
        if(!pw.is_object()||!pw.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=pw["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_push_transition(pw,&x);
      } else if(segment.contains("lumaWipe")){
        if(segment.contains("mixFramesQ16"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &lw=segment["lumaWipe"];
        if(!lw.is_object()||!lw.contains("progress"))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        const auto &progress=lw["progress"];
        if(!progress.is_array()||progress.size()!=static_cast<size_t>(length))throw Error("UNSUPPORTED_EDIT_TECHNIQUE");
        for(const auto &x:progress)parse_luma_wipe(lw,&x);
      } else {
        if(!segment.contains("mixFramesQ16"))throw Error("DISSOLVE_RECIPE_FIELDS");
        const auto &v=segment["mixFramesQ16"];if(!v.is_array()||v.size()!=static_cast<size_t>(length))throw Error("DISSOLVE_SCHEDULE_RANGE");
        for(const auto &x:v)if(!x.is_number_integer()||x<0||x>65536)throw Error("DISSOLVE_MIX_RANGE");
      }
    } else if(segment.contains("mixFramesQ16")||segment.contains("lumaWipe")||segment.contains("push")||segment.contains("slide")||segment.contains("wipe")||segment.contains("dipToColor")||segment.contains("irisWipe")||segment.contains("clockWipe")||segment.contains("zoom"))throw Error("DISSOLVE_RECIPE_FIELDS");
    right_transforms.push_back(rt);
    transform_schedules.push_back(build_frame_transforms(segment, length, transforms.back()));
    right_transform_schedules.push_back(segment.contains("secondary")?build_frame_transforms(segment["secondary"], length, rt):std::vector<Transform2d>{});
    integer(segment, "streamIndex", 0, 63);
    if (begin < last_end || length > count - begin)
      throw Error("SEGMENT_OVERLAP_OR_RANGE");
    last_end = begin + length;
    local_file(segment.at("path").get<std::string>());
  }
  if (recipe.contains("audio")) {
    const int64_t num = count * static_cast<int64_t>(fps.den) * 48000,
                  den = fps.num;
    int64_t expected = num / den, rem = num % den;
    if (rem * 2 > den || (rem * 2 == den && expected % 2))
      ++expected;
    if (integer(recipe["audio"], "sampleCount", 1, 8LL * 3600 * 48000) != expected)
      throw Error("AUDIO_LENGTH_MISMATCH");
  }
  std::set<int64_t> capture_frames;
  J captures=J::array();
  if(recipe.contains("captureFrames")) {
    const auto &v=recipe["captureFrames"];
    if(!v.is_array() || v.size()>4) throw Error("CAPTURE_LIMIT");
    for(const auto &n:v) {
      if(!n.is_number_integer() || n.get<int64_t>()<0 || n.get<int64_t>()>=count || !capture_frames.insert(n.get<int64_t>()).second)
        throw Error("CAPTURE_RANGE");
    }
  }
  const auto epoch = engine.epoch.load();
  engine.encoded_audio_samples = 0;
  engine.rendered_video_frames = 0;
  Output out;
  out.open(recipe.at("outputPath").get<std::string>(), w, h, fps,
           recipe.value("audio", J(nullptr)));
  if (out.audio)
    out.audio->check = [&engine, epoch] {
      if (engine.epoch.load() != epoch)
        throw Error("CANCELED");
    };
  struct ExportDecoderSlot {
    std::unique_ptr<Input> input;
    std::string path;
    int stream_index = -1;
    bool is_still = false;
    std::unique_ptr<AVFrame, void(*)(AVFrame*)> still_norm{
        nullptr, [](AVFrame *p) { owned_frame_free(&p); }};
    std::unique_ptr<AVFrame, void(*)(AVFrame*)> still_canvas{
        nullptr, [](AVFrame *p) { owned_frame_free(&p); }};
    AVFrame *still_frame = nullptr;

    void reset() {
      still_frame = nullptr;
      still_canvas.reset();
      still_norm.reset();
      input.reset();
      path.clear();
      stream_index = -1;
      is_still = false;
    }

    void prepare_for(const std::string &seg_path, int seg_stream,
                     const J &seg_source_start, int w, int h, AVRational fps,
                     const std::function<void()> &check) {
      if (input && path == seg_path && stream_index == seg_stream) {
        if (is_still && still_frame != nullptr) {
          return;
        }
        if (!is_still && input->current != nullptr) {
          const auto first_target = target_ticks(
              seg_source_start, 0, av_inv_q(fps),
              input->format->streams[input->video]);
          if (first_target >= input->pts(input->current)) {
            return;
          }
        }
      }
      reset();
      auto next_in = std::make_unique<Input>();
      next_in->check = check;
      next_in->open(seg_path);
      next_in->video = seg_stream;
      if (next_in->video < 0 ||
          static_cast<unsigned>(next_in->video) >= next_in->format->nb_streams ||
          next_in->format->streams[next_in->video]->codecpar->codec_type !=
              AVMEDIA_TYPE_VIDEO)
        throw Error("VIDEO_STREAM_REQUIRED");
      next_in->prepare();
      const bool still = still_image_format(next_in->format);
      if (still) {
        auto *st = next_in->format->streams[next_in->video];
        if (st->start_time == AV_NOPTS_VALUE)
          st->start_time = 0;
        next_in->current = next_in->decode();
        if (!next_in->current)
          throw Error("EMPTY_VIDEO");
        if (next_in->current->best_effort_timestamp == AV_NOPTS_VALUE)
          next_in->current->best_effort_timestamp = 0;
        next_in->next = next_in->decode();
        AVFrame *norm = ensure_yuv420p_bt709_limited(
            next_in->current, still_norm, next_in->check);
        still_frame =
            fit_yuv420p_into_canvas(norm, w, h, still_canvas, next_in->check);
      }
      input = std::move(next_in);
      path = seg_path;
      stream_index = seg_stream;
      is_still = still;
    }

    AVFrame *frame_at(const J &seg_source_start, int64_t offset, AVRational fps) {
      if (is_still) return still_frame;
      const auto target = target_ticks(
          seg_source_start, offset, av_inv_q(fps),
          input->format->streams[input->video]);
      return input->at(target);
    }
  };

  const std::function<void()> cancel_check = [&engine, epoch] {
    if (engine.epoch.load() != epoch)
      throw Error("CANCELED");
  };
  ExportDecoderSlot primary_slot, secondary_slot;
  size_t si = 0;
  int current_segment = -1;
  for (int64_t frame = 0; frame < count; frame++) {
    cancel_check();
    while (si < segments.size() &&
           frame >= segments[si]["startFrame"].get<int64_t>() +
                        segments[si]["frameCount"].get<int64_t>())
      si++;
    AVFrame *source = nullptr, *second = nullptr;
    if (si < segments.size() &&
        frame >= segments[si]["startFrame"].get<int64_t>()) {
      const auto &seg = segments[si];
      if (current_segment != static_cast<int>(si)) {
        primary_slot.prepare_for(
            seg.at("path").get<std::string>(),
            seg.at("streamIndex").get<int>(),
            seg.at("sourceStart"), w, h, fps, cancel_check);
        if (seg.contains("secondary")) {
          const auto &r = seg["secondary"];
          secondary_slot.prepare_for(
              r.at("path").get<std::string>(),
              r.at("streamIndex").get<int>(),
              r.at("sourceStart"), w, h, fps, cancel_check);
        } else {
          secondary_slot.reset();
        }
        current_segment = static_cast<int>(si);
      }
      const int64_t seg_offset = frame - seg.at("startFrame").get<int64_t>();
      source = primary_slot.frame_at(seg.at("sourceStart"), seg_offset, fps);
      if (secondary_slot.input) {
        const auto &r = seg["secondary"];
        second = secondary_slot.frame_at(r.at("sourceStart"), seg_offset, fps);
      }
    }
    int opacity = source ? segments[si].value("opacityQ16",65536) : 65536;
    if(source && segments[si].contains("opacityFramesQ16"))opacity=segments[si]["opacityFramesQ16"][frame-segments[si]["startFrame"].get<int64_t>()].get<int>();
    int opacity_b=65536,mix=0;
    const LumaWipe *luma_ptr=nullptr;
    LumaWipe luma_store;
    const PushTransition *push_ptr=nullptr;
    PushTransition push_store;
    const SlideTransition *slide_ptr=nullptr;
    SlideTransition slide_store;
    const WipeTransition *wipe_ptr=nullptr;
    WipeTransition wipe_store;
    const DipToColorTransition *dip_ptr=nullptr;
    DipToColorTransition dip_store;
    const IrisWipeTransition *iris_ptr=nullptr;
    IrisWipeTransition iris_store;
    const ClockWipeTransition *clock_ptr=nullptr;
    ClockWipeTransition clock_store;
    const ZoomTransition *zoom_ptr=nullptr;
    ZoomTransition zoom_store;
    if(second){const auto &r=segments[si]["secondary"];const auto at=frame-segments[si]["startFrame"].get<int64_t>();opacity_b=r.contains("opacityFramesQ16")?r["opacityFramesQ16"][at].get<int>():r.value("opacityQ16",65536);
      if(segments[si].contains("zoom")){zoom_store=parse_zoom_transition(segments[si]["zoom"],&segments[si]["zoom"]["progress"][at]);zoom_ptr=&zoom_store;}
      else if(segments[si].contains("clockWipe")){clock_store=parse_clock_wipe_transition(segments[si]["clockWipe"],&segments[si]["clockWipe"]["progress"][at]);clock_ptr=&clock_store;}
      else if(segments[si].contains("irisWipe")){iris_store=parse_iris_wipe_transition(segments[si]["irisWipe"],&segments[si]["irisWipe"]["progress"][at]);iris_ptr=&iris_store;}
      else if(segments[si].contains("dipToColor")){dip_store=parse_dip_to_color_transition(segments[si]["dipToColor"],&segments[si]["dipToColor"]["progress"][at]);dip_ptr=&dip_store;}
      else if(segments[si].contains("wipe")){wipe_store=parse_wipe_transition(segments[si]["wipe"],&segments[si]["wipe"]["progress"][at]);wipe_ptr=&wipe_store;}
      else if(segments[si].contains("slide")){slide_store=parse_slide_transition(segments[si]["slide"],&segments[si]["slide"]["progress"][at]);slide_ptr=&slide_store;}
      else if(segments[si].contains("push")){push_store=parse_push_transition(segments[si]["push"],&segments[si]["push"]["progress"][at]);push_ptr=&push_store;}
      else if(segments[si].contains("lumaWipe")){luma_store=parse_luma_wipe(segments[si]["lumaWipe"],&segments[si]["lumaWipe"]["progress"][at]);luma_ptr=&luma_store;}
      else mix=segments[si]["mixFramesQ16"][at].get<int>();}
    const auto at=source?frame-segments[si]["startFrame"].get<int64_t>():int64_t{0};
    const Transform2d xf=source?(transform_schedules[si].empty()?transforms[si]:transform_schedules[si][static_cast<size_t>(at)]):Transform2d{};
    const Transform2d rxf=second?(right_transform_schedules[si].empty()?right_transforms[si]:right_transform_schedules[si][static_cast<size_t>(at)]):Transform2d{};
    out.render(source,frame,opacity,[&]{if(engine.epoch.load()!=epoch) throw Error("CANCELED");},
      [&](AVFrame *actual){
        if(capture_frames.count(frame)) {
          const auto px=preview_pixels(actual);
          captures.push_back(J{{"frame",frame},{"width",px.width},{"height",px.height},{"rgba",px.pixels},{"stage","actual-yuv420-before-encoder"}});
        }
      }, xf,second,opacity_b,rxf,mix,luma_ptr,push_ptr,slide_ptr,wipe_ptr,dip_ptr,iris_ptr,clock_ptr,zoom_ptr);
    engine.rendered_video_frames=frame+1;
    if (out.audio) {
      const int64_t end = av_rescale_q_rnd(
          frame + 1, av_inv_q(fps), AVRational{1, 48000}, AV_ROUND_NEAR_INF);
      out.audio->until(end);
      engine.encoded_audio_samples = out.audio->sent;
    }
  }
  out.finish();
  return J{{"frames", count},
           {"audio", out.audio ? "aac" : "notRequested"},
           {"audioFrameSize",
            out.audio ? J(out.audio->encoder->frame_size) : J(nullptr)},
           {"audioInitialPadding",
            out.audio ? J(out.audio->encoder->initial_padding) : J(nullptr)},
           {"preEncoderSamples", captures},
           {"encoder", "libx264"},
           {"container", "mp4"}};
}
} // namespace

// Final program-frame conversion (revised plan 2026-12-11): RGBA full →
// YUV420 BT.709 limited, no scale. Odd sizes refuse PROGRAM_FRAME_ODD_DIMENSION.
J program_rgba_to_yuv420(const J &recipe) {
  if (!recipe.contains("width") || !recipe.contains("height") ||
      !recipe["width"].is_number_integer() ||
      !recipe["height"].is_number_integer())
    throw Error("RECIPE_FIELDS");
  const int width = recipe["width"].get<int>();
  const int height = recipe["height"].get<int>();
  if (width < 2 || height < 2 || width > kMaxFrameEdge || height > kMaxFrameEdge)
    throw Error("FRAME_SIZE_LIMIT");
  if ((width & 1) || (height & 1))
    throw Error("PROGRAM_FRAME_ODD_DIMENSION");
  if (!recipe.contains("rgbaPath") || !recipe["rgbaPath"].is_string())
    throw Error("RECIPE_FIELDS");
  const auto rgba_path = recipe["rgbaPath"].get<std::string>();
  std::ifstream in(rgba_path, std::ios::binary);
  if (!in)
    throw Error("LOCAL_FILE_REQUIRED");
  const size_t expect = static_cast<size_t>(width) * height * 4;
  std::vector<uint8_t> rgba(expect);
  in.read(reinterpret_cast<char *>(rgba.data()),
          static_cast<std::streamsize>(expect));
  if (static_cast<size_t>(in.gcount()) != expect)
    throw Error("RECIPE_TYPE");

  std::unique_ptr<AVFrame, void (*)(AVFrame *)> src(owned_frame_alloc(),
                                                    [](AVFrame *f) {
                                                      if (f)
                                                        owned_frame_free(&f);
                                                    });
  if (!src)
    throw Error("OUT_OF_MEMORY");
  src->format = AV_PIX_FMT_RGBA;
  src->width = width;
  src->height = height;
  src->color_primaries = AVCOL_PRI_BT709;
  src->color_trc = AVCOL_TRC_BT709;
  src->colorspace = AVCOL_SPC_BT709;
  src->color_range = AVCOL_RANGE_JPEG; // full-range RGBA
  ok(av_frame_get_buffer(src.get(), 32));
  for (int y = 0; y < height; ++y) {
    std::memcpy(src->data[0] + y * src->linesize[0],
                rgba.data() + static_cast<size_t>(y) * width * 4,
                static_cast<size_t>(width) * 4);
  }

  std::unique_ptr<AVFrame, void (*)(AVFrame *)> owned(nullptr, [](AVFrame *f) {
    if (f)
      owned_frame_free(&f);
  });
  auto *dst = ensure_yuv420p_bt709_limited(src.get(), owned, {});
  // ensure_yuv420p may even-round; we already refused odds, so sizes match.
  if (dst->width != width || dst->height != height)
    throw Error("SCALING_FAILED");

  const size_t y_sz = static_cast<size_t>(width) * height;
  const size_t c_sz = static_cast<size_t>(width / 2) * (height / 2);
  std::vector<uint8_t> y_plane(y_sz), u_plane(c_sz), v_plane(c_sz);
  for (int row = 0; row < height; ++row)
    std::memcpy(y_plane.data() + static_cast<size_t>(row) * width,
                dst->data[0] + row * dst->linesize[0], width);
  for (int row = 0; row < height / 2; ++row) {
    std::memcpy(u_plane.data() + static_cast<size_t>(row) * (width / 2),
                dst->data[1] + row * dst->linesize[1], width / 2);
    std::memcpy(v_plane.data() + static_cast<size_t>(row) * (width / 2),
                dst->data[2] + row * dst->linesize[2], width / 2);
  }

  if (recipe.contains("yPath") && recipe["yPath"].is_string()) {
    auto write_plane = [](const std::string &path,
                          const std::vector<uint8_t> &bytes) {
      std::ofstream out(path, std::ios::binary | std::ios::trunc);
      if (!out)
        throw Error("LOCAL_FILE_REQUIRED");
      out.write(reinterpret_cast<const char *>(bytes.data()),
                static_cast<std::streamsize>(bytes.size()));
      if (!out)
        throw Error("LOCAL_FILE_REQUIRED");
    };
    if (!recipe.contains("uPath") || !recipe.contains("vPath") ||
        !recipe["uPath"].is_string() || !recipe["vPath"].is_string())
      throw Error("RECIPE_FIELDS");
    write_plane(recipe["yPath"].get<std::string>(), y_plane);
    write_plane(recipe["uPath"].get<std::string>(), u_plane);
    write_plane(recipe["vPath"].get<std::string>(), v_plane);
    return J{{"width", width},
             {"height", height},
             {"yPath", recipe["yPath"]},
             {"uPath", recipe["uPath"]},
             {"vPath", recipe["vPath"]}};
  }
  return J{{"width", width},
           {"height", height},
           {"y", y_plane},
           {"u", u_plane},
           {"v", v_plane}};
}

// Display conversion for final program YUV420: same as preview_pixels,
// max_long_edge defaults to 0 (no 128 shrink).
J program_yuv420_preview_pixels(const J &recipe) {
  if (!recipe.contains("width") || !recipe.contains("height") ||
      !recipe["width"].is_number_integer() ||
      !recipe["height"].is_number_integer())
    throw Error("RECIPE_FIELDS");
  const int width = recipe["width"].get<int>();
  const int height = recipe["height"].get<int>();
  if (width < 2 || height < 2 || width > kMaxFrameEdge || height > kMaxFrameEdge)
    throw Error("FRAME_SIZE_LIMIT");
  if ((width & 1) || (height & 1))
    throw Error("PROGRAM_FRAME_ODD_DIMENSION");
  const int max_long_edge =
      recipe.contains("maxLongEdge") && recipe["maxLongEdge"].is_number_integer()
          ? recipe["maxLongEdge"].get<int>()
          : 0;
  if (max_long_edge < 0)
    throw Error("RECIPE_FIELDS");

  auto read_plane = [&](const char *path_key, const char *array_key,
                        size_t expect) -> std::vector<uint8_t> {
    if (recipe.contains(path_key) && recipe[path_key].is_string()) {
      std::ifstream in(recipe[path_key].get<std::string>(), std::ios::binary);
      if (!in)
        throw Error("LOCAL_FILE_REQUIRED");
      std::vector<uint8_t> bytes(expect);
      in.read(reinterpret_cast<char *>(bytes.data()),
              static_cast<std::streamsize>(expect));
      if (static_cast<size_t>(in.gcount()) != expect)
        throw Error("RECIPE_TYPE");
      return bytes;
    }
    if (recipe.contains(array_key) && recipe[array_key].is_array()) {
      auto arr = recipe[array_key].get<std::vector<uint8_t>>();
      if (arr.size() != expect)
        throw Error("RECIPE_TYPE");
      return arr;
    }
    throw Error("RECIPE_FIELDS");
  };
  const size_t y_sz = static_cast<size_t>(width) * height;
  const size_t c_sz = static_cast<size_t>(width / 2) * (height / 2);
  auto y_plane = read_plane("yPath", "y", y_sz);
  auto u_plane = read_plane("uPath", "u", c_sz);
  auto v_plane = read_plane("vPath", "v", c_sz);

  std::unique_ptr<AVFrame, void (*)(AVFrame *)> frame(owned_frame_alloc(),
                                                      [](AVFrame *f) {
                                                        if (f)
                                                          owned_frame_free(&f);
                                                      });
  if (!frame)
    throw Error("OUT_OF_MEMORY");
  frame->format = AV_PIX_FMT_YUV420P;
  frame->width = width;
  frame->height = height;
  frame->color_primaries = AVCOL_PRI_BT709;
  frame->color_trc = AVCOL_TRC_BT709;
  frame->colorspace = AVCOL_SPC_BT709;
  frame->color_range = AVCOL_RANGE_MPEG;
  ok(av_frame_get_buffer(frame.get(), 32));
  for (int row = 0; row < height; ++row)
    std::memcpy(frame->data[0] + row * frame->linesize[0],
                y_plane.data() + static_cast<size_t>(row) * width, width);
  for (int row = 0; row < height / 2; ++row) {
    std::memcpy(frame->data[1] + row * frame->linesize[1],
                u_plane.data() + static_cast<size_t>(row) * (width / 2),
                width / 2);
    std::memcpy(frame->data[2] + row * frame->linesize[2],
                v_plane.data() + static_cast<size_t>(row) * (width / 2),
                width / 2);
  }
  auto pixels = preview_pixels(frame.get(), max_long_edge);
  return J{{"width", pixels.width},
           {"height", pixels.height},
           {"rgba", pixels.pixels}};
}


extern "C" {
uint64_t sm_live_owned_frames(void){return live_owned_frames.load();}
uint64_t sm_rendered_video_frames(uint64_t h,const char *ns){try{return engine(h,ns)->rendered_video_frames.load();}catch(...){return 0;}}
uint32_t sm_abi_version(void) { return 1; }
uint64_t sm_create(const char *ns) {
  try {
    if (!ns || !*ns || std::strlen(ns) > 1024)
      return 0;
    std::lock_guard guard(registry_lock);
    if (next_handle == std::numeric_limits<uint64_t>::max())
      return 0;
    const auto id = next_handle++;
    engines.emplace(id, std::make_shared<Engine>(ns));
    return id;
  } catch (...) {
    return 0;
  }
}
int32_t sm_close(uint64_t h, const char *ns) {
  try {
    auto e = engine(h, ns);
    e->epoch.fetch_add(1);
#ifdef STUDIO_ENABLE_PULSE
    {
      std::lock_guard playback_guard(e->playback_mutex);
      e->playback_closed = true;
      e->playback.reset();
    }
#endif
    std::lock_guard guard(registry_lock);
    engines.erase(h);
    return 0;
  } catch (...) {
    return -1;
  }
}
uint64_t sm_cancel_epoch(uint64_t h, const char *ns) {
  try {
    return engine(h, ns)->epoch.load();
  } catch (...) {
    return UINT64_MAX;
  }
}
int32_t sm_cancel(uint64_t h, const char *ns) {
  try {
    auto e = engine(h, ns);
    e->epoch.fetch_add(1);
#ifdef STUDIO_ENABLE_PULSE
    {
      std::lock_guard playback_guard(e->playback_mutex);
      e->playback.reset();
    }
#endif
    return 0;
  } catch (...) {
    return -1;
  }
}
uint64_t sm_encoded_audio_samples(uint64_t h, const char *ns) {
  try {
    return engine(h, ns)->encoded_audio_samples.load();
  } catch (...) {
    return UINT64_MAX;
  }
}
char *sm_capabilities(void) {
  return boundary([] {
    return J{
        {"abi", 1},
        {"avformatVersion", avformat_version()},
        {"avcodecVersion", avcodec_version()},
        {"ffmpegVersion", av_version_info()},
        {"configuration", avcodec_configuration()},
        {"decoderH264", avcodec_find_decoder(AV_CODEC_ID_H264) != nullptr},
        {"encoderH264", avcodec_find_encoder_by_name("libx264") != nullptr},
        {"networkAllowed", false},
        {"sourcePreview128", true},
        {"programYuv420ConvertV1", true},
        {"linearDissolveV1", true},
        {"lumaWipeCpuV1", true},
        {"pushTransitionCpuV1", true},
        {"slideTransitionCpuV1", true},
        {"wipeTransitionCpuV1", true},
        {"dipToColorTransitionCpuV1", true},
        {"irisWipeTransitionCpuV1", true},
        {"clockWipeTransitionCpuV1", true},
        {"zoomTransitionCpuV1", true},
        {"videoTrackLayerCoverageV1", true},
        {"videoTrackStackLinearSourceOverV1", true},
        {"staticRasterV1", true},
        {"linearRasterKeyframesV1", true},
        {"continuousSubsegmentDecoderReuseV1", true},
        {"staticTransform2dV1", true},
        {"linearTransform2dKeyframesV1", true},
        {"linearOpacityV1", true},
        {"linearOpacityKeyframesV1", true},
        {"audioExport", avcodec_find_encoder(AV_CODEC_ID_AAC) != nullptr &&
                            avcodec_find_encoder_by_name("libx264") != nullptr},
        {"avcodecLicense", avcodec_license()},
        {"swresampleLicense", swresample_license()},
        {"pcm48kStereoV1", true},
        {"decoderAAC", avcodec_find_decoder(AV_CODEC_ID_AAC) != nullptr},
        {"deviceAudioClock", false},
        {"pulseServicePlaybackV1", pulse_enabled},
        {"pulseTimingInterpolation", false},
        {"swresampleVersion", swresample_version()},
        {"aacMux48kV1", avcodec_find_encoder(AV_CODEC_ID_AAC) != nullptr},
        {"hardwareAcceleration", false}};
  });
}
char *sm_playback(uint64_t h, const char *ns, const char *text) {
#ifdef STUDIO_ENABLE_PULSE
  return boundary([&] {
    auto e = engine(h, ns);
    std::lock_guard guard(e->playback_mutex);
    if (e->playback_closed)
      throw Error("ENGINE_CLOSED");
    if (!text || std::strlen(text) > 4096)
      throw Error("RECIPE_LIMIT");
    auto r = parse_recipe(text);
    auto op = r.at("op").get<std::string>();
    if (op == "stop") {
      e->playback.reset();
      return J{{"state", "stopped"}, {"epoch", ++e->playback_epoch}};
    }
    if (op == "open") {
      if (e->playback)
        throw Error("PLAYBACK_BUSY");
      auto next = std::make_unique<PulsePlayback>(r, ++e->playback_epoch);
      e->playback = std::move(next);
    } else if (op == "seek" || op == "rebind") {
      if (!e->playback)
        throw Error("PLAYBACK_NOT_OPEN");
      auto recipe = e->playback->recipe;
      recipe["startSample"] = op == "seek"
                                  ? r.at("sample")
                                  : e->playback->status().at("presentedSample");
      recipe["paused"] = op == "rebind" ? true : e->playback->paused.load();
      if (op == "rebind" && r.contains("sink"))
        recipe["sink"] = r["sink"];
      if (!recipe["startSample"].is_number_integer() ||
          recipe["startSample"].get<int64_t>() < 0 ||
          recipe["startSample"].get<int64_t>() >=
              recipe["sampleCount"].get<int64_t>())
        throw Error("PLAYBACK_RANGE");
      auto sink = recipe.value("sink", std::string{});
      if (sink.size() > 128 ||
          sink.find_first_not_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRS"
                                 "TUVWXYZ0123456789._-") != std::string::npos)
        throw Error("AUDIO_SINK_NAME");
      e->playback.reset();
      e->playback =
          std::make_unique<PulsePlayback>(recipe, ++e->playback_epoch);
    } else if (op == "pause" || op == "resume") {
      if (!e->playback)
        throw Error("PLAYBACK_NOT_OPEN");
      const auto status = e->playback->status();
      auto state = status.at("state").get<std::string>();
      if (state == "interrupted" || state == "finished")
        throw Error("PLAYBACK_REBIND_OR_SEEK_REQUIRED");
      if (op == "resume" && state == "paused" &&
          status.at("presentedSample").get<int64_t>() < e->playback->total) {
        if (!status.at("clockValid").get<bool>())
          throw Error("CLOCK_TIMING_UNAVAILABLE");
        // Never reuse stale server queue/timing history after a cork interval.
        // Rebuild from the acknowledged service sample, NOT elapsed wall time.
        auto recipe = e->playback->recipe;
        const auto sample = status.at("presentedSample").get<int64_t>();
        const auto tail = std::max<int64_t>(
            0, status.at("baseSample").get<int64_t>() +
                   status.at("submittedSamples").get<int64_t>() - sample);
        recipe["startSample"] = sample;
        recipe["paused"] = false;
        e->playback.reset();
        e->playback =
            std::make_unique<PulsePlayback>(recipe, ++e->playback_epoch, tail);
      } else {
        e->playback->paused.store(op == "pause");
      }
    } else if (op != "status")
      throw Error("PLAYBACK_COMMAND_UNKNOWN");
    return e->playback ? e->playback->status()
                       : J{{"state", "stopped"}, {"epoch", e->playback_epoch}};
  });
#else
  (void)h;
  (void)ns;
  (void)text;
  return boundary(
      []() -> J { throw Error("AUDIO_SINK_PLATFORM_UNAVAILABLE"); });
#endif
}
char *sm_probe(uint64_t h, const char *ns, const char *path) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("RESOURCE_BUSY");
    if (!path)
      throw Error("LOCAL_FILE_REQUIRED");
    Input in;
    const auto epoch = e->epoch.load();
    in.check = [e, epoch] {
      if (e->epoch.load() != epoch)
        throw Error("CANCELED");
    };
    in.open(path);
    return probe(in);
  });
}
char *sm_decode_audio(uint64_t h, const char *ns, const char *text) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("ENGINE_BUSY");
    if (!text || std::strlen(text) > 4096)
      throw Error("RECIPE_LIMIT");
    return decode_audio(*e, parse_recipe(text));
  });
}
char *sm_preview(uint64_t h, const char *ns, const char *recipe) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("RESOURCE_BUSY");
    if (!recipe || std::strlen(recipe) > 4096)
      throw Error("RECIPE_LIMIT");
    return preview(*e, parse_recipe(recipe));
  });
}
char *sm_export(uint64_t h, const char *ns, const char *recipe) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("RESOURCE_BUSY");
    if (!recipe || std::strlen(recipe) > 4 * 1024 * 1024)
      throw Error("RECIPE_LIMIT");
    return render(*e, parse_recipe(recipe));
  });
}
char *sm_program_rgba_to_yuv420(uint64_t h, const char *ns, const char *text) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("RESOURCE_BUSY");
    if (!text || std::strlen(text) > 4 * 1024 * 1024)
      throw Error("RECIPE_LIMIT");
    return program_rgba_to_yuv420(parse_recipe(text));
  });
}
char *sm_program_yuv420_preview_pixels(uint64_t h, const char *ns,
                                       const char *text) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("RESOURCE_BUSY");
    if (!text || std::strlen(text) > 4 * 1024 * 1024)
      throw Error("RECIPE_LIMIT");
    return program_yuv420_preview_pixels(parse_recipe(text));
  });
}
char *sm_preview_layer_coverage(uint64_t h, const char *ns,
                                const char *recipe) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("RESOURCE_BUSY");
    if (!recipe || std::strlen(recipe) > 4096)
      throw Error("RECIPE_LIMIT");
    return preview_layer_coverage(*e, parse_recipe(recipe));
  });
}
char *sm_compose_video_track_stack(uint64_t h, const char *ns,
                                   const char *text) {
  return boundary([&] {
    auto e = engine(h, ns);
    std::unique_lock lock(e->busy, std::try_to_lock);
    if (!lock.owns_lock())
      throw Error("RESOURCE_BUSY");
    if (!text || std::strlen(text) > 4 * 1024 * 1024)
      throw Error("RECIPE_LIMIT");
    return compose_video_track_stack(parse_recipe(text));
  });
}
void sm_string_free(char *text) { std::free(text); }
}
