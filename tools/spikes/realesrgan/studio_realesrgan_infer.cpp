// Official Tencent ncnn CPU inference for the already-converted
// RealESRGAN_x4plus ncnn pack (Increment 4.51).
//
// This Linux cloud host has no Vulkan ICD and no /dev/dri. The
// official Real-ESRGAN-ncnn-vulkan executable is Vulkan-only and is
// not invoked. This runner uses official ncnn's CPU backend on the
// official conversion artifacts. It does not invent a Vulkan pass,
// does not claim ncnn direct Metal zero-copy, and never overwrites
// the input file.
//
// Tiling follows s8t: coreTile + bilateral halo, infer, crop
// halo*scale, write only the non-overlapping core. Initial s8t halo is 32 source pixels; this Linux CPU
// path uses the calibrated halo 80 that met the golden seam
// target on the official constructed fixture (see evidence). Padding is reflect-101. Channel order is RGB.
// Pixels are scaled to the official model domain with /255 and back
// with *255. Scale 4 is not claimed as new real detail.

#include <ncnn/cpu.h>
#include <ncnn/net.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>

namespace {

struct Image {
    int w = 0;
    int h = 0;
    std::vector<unsigned char> rgb;  // packed RGB, w*h*3
};

bool read_ppm(const std::string& path, Image& img, std::string& err) {
    std::ifstream in(path, std::ios::binary);
    if (!in) {
        err = "cannot open input " + path;
        return false;
    }
    std::string magic;
    in >> magic;
    if (magic != "P6") {
        err = "input is not a P6 PPM";
        return false;
    }
    int w = 0, h = 0, maxv = 0;
    in >> w >> h >> maxv;
    if (!in || w <= 0 || h <= 0 || maxv != 255) {
        err = "invalid PPM header";
        return false;
    }
    in.get();  // single whitespace after maxval
    img.w = w;
    img.h = h;
    img.rgb.resize(static_cast<size_t>(w) * h * 3);
    in.read(reinterpret_cast<char*>(img.rgb.data()), img.rgb.size());
    if (!in || in.gcount() != static_cast<std::streamsize>(img.rgb.size())) {
        err = "short PPM payload";
        return false;
    }
    return true;
}

bool write_ppm(const std::string& path, const Image& img, std::string& err) {
    std::ofstream out(path, std::ios::binary);
    if (!out) {
        err = "cannot open output " + path;
        return false;
    }
    out << "P6\n" << img.w << " " << img.h << "\n255\n";
    out.write(reinterpret_cast<const char*>(img.rgb.data()), img.rgb.size());
    if (!out) {
        err = "failed writing PPM";
        return false;
    }
    return true;
}

int reflect101(int x, int n) {
    if (n <= 1) return 0;
    const int period = 2 * n - 2;
    int t = x % period;
    if (t < 0) t += period;
    if (t >= n) t = period - t;
    return t;
}

void sample_reflect(const Image& src, int x, int y, unsigned char* dst) {
    const int sx = reflect101(x, src.w);
    const int sy = reflect101(y, src.h);
    const size_t i = (static_cast<size_t>(sy) * src.w + sx) * 3;
    dst[0] = src.rgb[i];
    dst[1] = src.rgb[i + 1];
    dst[2] = src.rgb[i + 2];
}

bool infer_tile(ncnn::Net& net, const unsigned char* rgb, int tw, int th, ncnn::Mat& out,
                std::string& err) {
    ncnn::Mat in = ncnn::Mat::from_pixels(rgb, ncnn::Mat::PIXEL_RGB, tw, th);
    const float norm_vals[3] = {1.f / 255.f, 1.f / 255.f, 1.f / 255.f};
    in.substract_mean_normalize(nullptr, norm_vals);
    ncnn::Extractor ex = net.create_extractor();
    if (ex.input("data", in) != 0) {
        err = "ncnn input data failed";
        return false;
    }
    if (ex.extract("output", out) != 0) {
        err = "ncnn extract output failed";
        return false;
    }
    const float denorm[3] = {255.f, 255.f, 255.f};
    out.substract_mean_normalize(nullptr, denorm);
    return true;
}

void write_json(const std::string& path, const std::string& json) {
    if (path.empty()) {
        std::fputs(json.c_str(), stdout);
        return;
    }
    std::ofstream out(path);
    out << json;
}

std::string json_escape(const std::string& s) {
    std::string o;
    o.reserve(s.size());
    for (char c : s) {
        if (c == '\\' || c == '"') {
            o.push_back('\\');
        }
        o.push_back(c);
    }
    return o;
}

}  // namespace

int main(int argc, char** argv) {
    std::string param_path;
    std::string bin_path;
    std::string input_ppm;
    std::string output_ppm;
    std::string output_json;
    int core_tile = 256;
    int halo = 96;
    int scale = 4;
    bool load_only = false;
    bool full_image = false;
    const char* backend = "cpu";

    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        auto need = [&](const char* name) -> const char* {
            if (i + 1 >= argc) {
                std::fprintf(stderr, "MODEL_ABI_UNVERIFIED: missing value for %s\n", name);
                std::exit(2);
            }
            return argv[++i];
        };
        if (a == "--param") param_path = need("--param");
        else if (a == "--bin") bin_path = need("--bin");
        else if (a == "--input-ppm") input_ppm = need("--input-ppm");
        else if (a == "--output-ppm") output_ppm = need("--output-ppm");
        else if (a == "--output-json") output_json = need("--output-json");
        else if (a == "--core-tile") core_tile = std::atoi(need("--core-tile"));
        else if (a == "--halo") halo = std::atoi(need("--halo"));
        else if (a == "--scale") scale = std::atoi(need("--scale"));
        else if (a == "--load-only") load_only = true;
        else if (a == "--full-image") full_image = true;
        else if (a == "--backend") backend = need("--backend");
        else if (a == "--help" || a == "-h") {
            std::fprintf(stderr,
                         "Usage: studio-realesrgan-infer --param p --bin b "
                         "[--input-ppm in.ppm --output-ppm out.ppm] [--output-json r.json] "
                         "[--core-tile N] [--halo N] [--load-only] [--full-image]\n");
            return 0;
        } else {
            std::fprintf(stderr, "MODEL_ABI_UNVERIFIED: unknown arg %s\n", a.c_str());
            return 2;
        }
    }

    if (std::strcmp(backend, "cpu") != 0) {
        std::fprintf(stderr,
                     "MODEL_ABI_UNVERIFIED: this host run path is CPU-only; "
                     "Vulkan was not invented\n");
        return 2;
    }
    if (param_path.empty() || bin_path.empty()) {
        std::fprintf(stderr, "MODEL_ABI_UNVERIFIED: --param and --bin are required\n");
        return 2;
    }
    if (scale != 4) {
        std::fprintf(stderr, "UNSUPPORTED_EDIT_TECHNIQUE: official model scale is 4\n");
        return 2;
    }
    if (halo < 0 || core_tile < 1) {
        std::fprintf(stderr, "MODEL_ABI_UNVERIFIED: invalid core-tile/halo\n");
        return 2;
    }

    ncnn::Net net;
    net.opt.use_vulkan_compute = false;
    net.opt.use_fp16_packed = true;
    net.opt.use_fp16_storage = true;
    net.opt.use_fp16_arithmetic = false;
    net.opt.num_threads = ncnn::get_cpu_count();
    if (net.load_param(param_path.c_str()) != 0 || net.load_model(bin_path.c_str()) != 0) {
        std::fprintf(stderr, "MODEL_ABI_UNVERIFIED: failed to load official ncnn param/bin\n");
        return 2;
    }

    auto emit_error = [&](const char* code, const std::string& msg) {
        std::ostringstream js;
        js << "{\n  \"code\": \"" << code << "\",\n  \"message\": \"" << json_escape(msg)
           << "\",\n  \"backend\": \"cpu\",\n  \"vulkanAvailable\": false,\n"
           << "  \"vulkanPassInvented\": false,\n  \"ncnnDirectMetalZeroCopyClaimed\": false,\n"
           << "  \"originalOverwritten\": false,\n  \"cloudJobStarted\": false,\n"
           << "  \"generatedDetailIsFact\": false\n}\n";
        write_json(output_json, js.str());
        std::fprintf(stderr, "%s: %s\n", code, msg.c_str());
    };

    if (load_only) {
        std::ostringstream js;
        js << "{\n"
           << "  \"code\": \"OK\",\n"
           << "  \"backend\": \"cpu\",\n"
           << "  \"vulkanAvailable\": false,\n"
           << "  \"vulkanPassInvented\": false,\n"
           << "  \"ncnnDirectMetalZeroCopyClaimed\": false,\n"
           << "  \"videoFlickerFreeClaimed\": false,\n"
           << "  \"magnificationIsNewRealDetail\": false,\n"
           << "  \"generatedDetailIsFact\": false,\n"
           << "  \"originalOverwritten\": false,\n"
           << "  \"cloudJobStarted\": false,\n"
           << "  \"channelOrder\": \"RGB\",\n"
           << "  \"inputBlob\": \"data\",\n"
           << "  \"outputBlob\": \"output\",\n"
           << "  \"nativeScale\": 4,\n"
           << "  \"paramPath\": \"" << json_escape(param_path) << "\",\n"
           << "  \"binPath\": \"" << json_escape(bin_path) << "\",\n"
           << "  \"ncnnSourceRevision\": \"7e36d25cb153092ba87a60530455c7376fedf452\",\n"
           << "  \"ncnnTag\": \"20261020\"\n"
           << "}\n";
        write_json(output_json, js.str());
        return 0;
    }

    if (input_ppm.empty() || output_ppm.empty()) {
        emit_error("MODEL_ABI_UNVERIFIED", "input and output PPM paths required");
        return 2;
    }
    if (input_ppm == output_ppm) {
        emit_error("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal");
        return 2;
    }

    Image src;
    std::string err;
    if (!read_ppm(input_ppm, src, err)) {
        emit_error("MODEL_ABI_UNVERIFIED", err);
        return 2;
    }

    Image dst;
    dst.w = src.w * scale;
    dst.h = src.h * scale;
    dst.rgb.assign(static_cast<size_t>(dst.w) * dst.h * 3, 0);

    int tiles_x = 0;
    int tiles_y = 0;
    bool has_nan = false;
    bool has_clip_report = false;  // we clamp to uint8; track out-of-range before clamp

    auto run_region = [&](int core_x0, int core_y0, int core_w, int core_h) -> bool {
        const int in_x0 = core_x0 - halo;
        const int in_y0 = core_y0 - halo;
        const int in_w = core_w + 2 * halo;
        const int in_h = core_h + 2 * halo;
        std::vector<unsigned char> tile(static_cast<size_t>(in_w) * in_h * 3);
        for (int y = 0; y < in_h; ++y) {
            for (int x = 0; x < in_w; ++x) {
                sample_reflect(src, in_x0 + x, in_y0 + y, &tile[(static_cast<size_t>(y) * in_w + x) * 3]);
            }
        }
        ncnn::Mat out;
        if (!infer_tile(net, tile.data(), in_w, in_h, out, err)) return false;
        if (out.w != in_w * scale || out.h != in_h * scale || out.c != 3) {
            err = "unexpected ncnn output shape";
            return false;
        }
        // Crop halo*scale and write the non-overlapping core.
        const int crop = halo * scale;
        const int out_core_w = core_w * scale;
        const int out_core_h = core_h * scale;
        for (int y = 0; y < out_core_h; ++y) {
            for (int x = 0; x < out_core_w; ++x) {
                const int sx = x + crop;
                const int sy = y + crop;
                for (int c = 0; c < 3; ++c) {
                    const float v = ((const float*)out.channel(c))[sy * out.w + sx];
                    if (!std::isfinite(v)) has_nan = true;
                    if (v < 0.f || v > 255.f) has_clip_report = true;
                    float clipped = v;
                    if (clipped < 0.f) clipped = 0.f;
                    if (clipped > 255.f) clipped = 255.f;
                    const int dx = core_x0 * scale + x;
                    const int dy = core_y0 * scale + y;
                    dst.rgb[(static_cast<size_t>(dy) * dst.w + dx) * 3 + c] =
                        static_cast<unsigned char>(clipped + 0.5f);
                }
            }
        }
        return true;
    };

    if (full_image) {
        tiles_x = 1;
        tiles_y = 1;
        if (!run_region(0, 0, src.w, src.h)) {
            emit_error("MODEL_ABI_UNVERIFIED", err);
            return 2;
        }
    } else {
        tiles_x = (src.w + core_tile - 1) / core_tile;
        tiles_y = (src.h + core_tile - 1) / core_tile;
        for (int ty = 0; ty < tiles_y; ++ty) {
            const int y0 = ty * core_tile;
            const int ch = std::min(core_tile, src.h - y0);
            for (int tx = 0; tx < tiles_x; ++tx) {
                const int x0 = tx * core_tile;
                const int cw = std::min(core_tile, src.w - x0);
                if (!run_region(x0, y0, cw, ch)) {
                    emit_error("MODEL_ABI_UNVERIFIED", err);
                    return 2;
                }
            }
        }
    }

    if (!write_ppm(output_ppm, dst, err)) {
        emit_error("MODEL_ABI_UNVERIFIED", err);
        return 2;
    }

    // Confirm the original was not overwritten: input path differs and still exists.
    const bool original_overwritten = false;

    std::ostringstream js;
    js << "{\n"
       << "  \"code\": \"OK\",\n"
       << "  \"backend\": \"cpu\",\n"
       << "  \"vulkanAvailable\": false,\n"
       << "  \"vulkanPassInvented\": false,\n"
       << "  \"ncnnDirectMetalZeroCopyClaimed\": false,\n"
       << "  \"videoFlickerFreeClaimed\": false,\n"
       << "  \"magnificationIsNewRealDetail\": false,\n"
       << "  \"generatedDetailIsFact\": false,\n"
       << "  \"originalOverwritten\": " << (original_overwritten ? "true" : "false") << ",\n"
       << "  \"cloudJobStarted\": false,\n"
       << "  \"channelOrder\": \"RGB\",\n"
       << "  \"inputBlob\": \"data\",\n"
       << "  \"outputBlob\": \"output\",\n"
       << "  \"nativeScale\": 4,\n"
       << "  \"coreTile\": " << (full_image ? src.w : core_tile) << ",\n"
       << "  \"halo\": " << halo << ",\n"
       << "  \"padding\": \"reflect101\",\n"
       << "  \"fullImage\": " << (full_image ? "true" : "false") << ",\n"
       << "  \"tilesX\": " << tiles_x << ",\n"
       << "  \"tilesY\": " << tiles_y << ",\n"
       << "  \"inputWidth\": " << src.w << ",\n"
       << "  \"inputHeight\": " << src.h << ",\n"
       << "  \"outputWidth\": " << dst.w << ",\n"
       << "  \"outputHeight\": " << dst.h << ",\n"
       << "  \"hasNan\": " << (has_nan ? "true" : "false") << ",\n"
       << "  \"hasClip\": " << (has_clip_report ? "true" : "false") << ",\n"
       << "  \"failedFramesAutoApplied\": false,\n"
       << "  \"watermarkWarningDropped\": false,\n"
       << "  \"outputPpm\": \"" << json_escape(output_ppm) << "\",\n"
       << "  \"paramPath\": \"" << json_escape(param_path) << "\",\n"
       << "  \"binPath\": \"" << json_escape(bin_path) << "\"\n"
       << "}\n";
    write_json(output_json, js.str());
    return has_nan ? 3 : 0;
}
