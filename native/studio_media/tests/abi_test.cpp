#include "studio_media.h"
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <mutex>
#include <nlohmann/json.hpp>
#include <stdexcept>
#include <thread>
using J = nlohmann::json;
void require(bool b) {
  if (!b)
    throw std::runtime_error("assertion failed");
}
J response(char *s) {
  require(s);
  J j;
  try {
    j = J::parse(s);
  } catch (...) {
    sm_string_free(s);
    throw;
  }
  sm_string_free(s);
  return j;
}
size_t fds() {
  return std::distance(std::filesystem::directory_iterator("/proc/self/fd"),
                       std::filesystem::directory_iterator());
}
int main(int argc, char **argv) {
  try {
    require(argc == 2);
    std::string test = argv[1];
    require(sm_abi_version() == 1);
    const auto before = fds();
    if (test == "handles") {
      require(sm_create(nullptr) == 0);
      require(sm_create("") == 0);
      for (int i = 0; i < 100; i++) {
        auto a = sm_create("studio"), b = sm_create("image");
        require(a && b && a != b);
        require(response(sm_probe(a, "image", "/not/read"))["code"] ==
                "NAMESPACE_MISMATCH");
        require(sm_close(a, "image") == -1);
        require(sm_cancel(b, "studio") == -1);
        require(sm_cancel(a, "studio") == 0);
        require(sm_close(a, "studio") == 0);
        require(sm_close(a, "studio") == -1);
        require(response(sm_probe(a, "studio", "/not/read"))["code"] ==
                "INVALID_HANDLE");
        require(sm_close(b, "image") == 0);
      }
    } else if (test == "errors") {
      auto h = sm_create("test");
      for (auto path : {"https://example.invalid/media.mp4", "file:/etc/passwd",
                        "relative.mp4"})
        require(response(sm_probe(h, "test", path))["code"] ==
                "LOCAL_FILE_REQUIRED");
      require(!response(sm_export(h, "test", "not json"))["ok"].get<bool>());
      require(response(sm_export(h, "test", "{}"))["code"] == "RECIPE_FIELDS");
      require(
          response(sm_export(h, "test", "{\"width\":1,\"width\":2}"))["code"] ==
          "RECIPE_DUPLICATE_KEY");
      std::string deep(66, '[');
      deep += "0";
      deep += std::string(66, ']');
      require(response(sm_export(h, "test", deep.c_str()))["code"] ==
              "RECIPE_DEPTH_LIMIT");
      require(sm_close(h, "test") == 0);
    } else if (test == "cancel") {
      auto root =
          std::filesystem::temp_directory_path() /
          ("studio-cancel-" +
           std::to_string(
               std::chrono::steady_clock::now().time_since_epoch().count()));
      std::filesystem::create_directory(root);
      const auto pcm = root / "bounded.f32";
      {
        std::ofstream f(pcm, std::ios::binary);
        f.seekp(48000LL * 120 * 8 - 1);
        f.put(0);
      }
      for (int i = 0; i < 20; i++) {
        auto h = sm_create("cancel");
        std::atomic<bool> done = false;
        J result;
        J recipe = {
            {"outputPath", (root / (std::to_string(i) + ".pending")).string()},
            {"width", 720},
            {"height", 1280},
            {"fps", {{"n", 30}, {"d", 1}}},
            {"frameCount", 120000},
            {"segments", J::array()}};
        if (i >= 10) {
          recipe["frameCount"] = 3600;
          recipe["audio"] = {{"path", pcm.string()},
                             {"sampleCount", 48000 * 120}};
        }
        std::thread work([&] {
          result = response(sm_export(h, "cancel", recipe.dump().c_str()));
          done = true;
        });
        // Observe actual AAC input progress, not buffered file size or a sleep.
        // This diagnostic is NOT a device presentation clock.
        if (i >= 10) {
          const auto limit =
              std::chrono::steady_clock::now() + std::chrono::seconds(5);
          while (!done && sm_encoded_audio_samples(h, "cancel") < 4800 &&
                 std::chrono::steady_clock::now() < limit)
            std::this_thread::yield();
          if (done || sm_encoded_audio_samples(h, "cancel") < 4800) {
            sm_cancel(h, "cancel");
            work.join();
            throw std::runtime_error(
                "AAC cancellation missed active encoder progress");
          }
        }
        std::mutex m;
        std::condition_variable cv;
        std::unique_lock lock(m);
        const auto limit =
            std::chrono::steady_clock::now() + std::chrono::seconds(10);
        while (!done && std::chrono::steady_clock::now() < limit) {
          sm_cancel(h, "cancel");
          cv.wait_for(lock, std::chrono::milliseconds(1));
        }
        if (!done)
          sm_close(h, "cancel");
        work.join();
        require(result["code"] == "CANCELED");
        require(sm_close(h, "cancel") == 0);
        require(response(sm_probe(h, "cancel", "/not/read"))["code"] ==
                "INVALID_HANDLE");
      }
      std::filesystem::remove_all(root);
    } else if(test=="opacity_cancel" || test=="transform_cancel" || test=="dissolve_cancel" || test=="raster_cancel") {
      const auto *source=std::getenv("STUDIO_TEST_VIDEO");require(source && std::filesystem::is_regular_file(source));
      const auto root=std::filesystem::temp_directory_path()/("opacity-cancel-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));std::filesystem::create_directory(root);
      const auto initial=sm_live_owned_frames();
      for(int i=0;i<100;i++){
        const auto h=sm_create("opacity-cancel");std::atomic<bool> done=false;J result;
        J recipe={{"outputPath",(root/(std::to_string(i)+".mp4")).string()},{"width",320},{"height",180},{"fps",{{"n",30},{"d",1}}},{"frameCount",120000},{"segments",J::array({{{"path",source},{"startFrame",0},{"frameCount",90},{"sourceStart",{{"n","0"},{"d",1}}},{"streamIndex",0},{"opacityQ16",32768}}})}};
        auto &seg=recipe["segments"][0];seg.erase("opacityQ16");seg["opacityFramesQ16"]=J::array();for(int f=0;f<90;f++)seg["opacityFramesQ16"].push_back(f*65536/89);
        if(test=="transform_cancel")seg["transform2d"]={{"translateX",16},{"translateY",0},{"scaleX",.75},{"scaleY",.75},{"rotationDeg",15},{"anchorX",.5},{"anchorY",.5}};
        if(test=="dissolve_cancel" || test=="raster_cancel"){
          auto right=seg;right.erase("startFrame");right.erase("frameCount");right["transform2d"]={{"translateX",16},{"translateY",0},{"scaleX",.75},{"scaleY",.75},{"rotationDeg",15},{"anchorX",.5},{"anchorY",.5}};
          if(test=="raster_cancel"){
            seg["rasterEffects"]={{"crop",{{"left",.25},{"top",.1},{"right",.9},{"bottom",1}}},{"colorBasic",{{"exposureStops",2},{"contrast",.6},{"saturation",1.5}}}};
            right["rasterEffects"]={{"crop",{{"left",.1},{"top",0},{"right",.75},{"bottom",.9}}},{"colorBasic",{{"exposureStops",-1},{"contrast",1.2},{"saturation",.5}}}};
          }
          seg["secondary"]=right;seg["mixFramesQ16"]=J::array();for(int f=0;f<90;f++)seg["mixFramesQ16"].push_back(f*65536/89);
        }
        std::thread work([&]{result=response(sm_export(h,"opacity-cancel",recipe.dump().c_str()));done=true;});
        const auto limit=std::chrono::steady_clock::now()+std::chrono::seconds(8);
        while(!done && sm_rendered_video_frames(h,"opacity-cancel")<2 && std::chrono::steady_clock::now()<limit)std::this_thread::yield();
        const bool active=!done && sm_rendered_video_frames(h,"opacity-cancel")>=2;
        sm_cancel(h,"opacity-cancel");work.join();
        require(sm_close(h,"opacity-cancel")==0);
        require(active && result["code"]=="CANCELED");require(sm_live_owned_frames()==initial);
      }
      std::filesystem::remove_all(root);std::cout<<"100 active "<<test<<" cancellations; app-owned AVFrame delta=0; codec/GPU internal leak qualification NOT claimed\n";
    } else if (test == "raster_frames_reuse") {
      auto write_png = [](const std::filesystem::path &p, int w, int h, int seed) {
        auto crc32 = [](const uint8_t *data, size_t len) -> uint32_t {
          uint32_t c = 0xffffffffu;
          for (size_t i = 0; i < len; ++i) {
            c ^= data[i];
            for (int k = 0; k < 8; ++k)
              c = (c & 1u) ? (0xedb88320u ^ (c >> 1)) : (c >> 1);
          }
          return c ^ 0xffffffffu;
        };
        auto adler32 = [](const uint8_t *data, size_t len) -> uint32_t {
          uint32_t s1 = 1, s2 = 0;
          for (size_t i = 0; i < len; ++i) {
            s1 = (s1 + data[i]) % 65521u;
            s2 = (s2 + s1) % 65521u;
          }
          return (s2 << 16) | s1;
        };
        std::vector<uint8_t> out = {137, 80, 78, 71, 13, 10, 26, 10};
        auto push_be32 = [&](std::vector<uint8_t> &v, uint32_t x) {
          v.push_back((x >> 24) & 0xff); v.push_back((x >> 16) & 0xff);
          v.push_back((x >> 8) & 0xff); v.push_back(x & 0xff);
        };
        auto push_chunk = [&](const char tag[4], const std::vector<uint8_t> &payload) {
          push_be32(out, static_cast<uint32_t>(payload.size()));
          const size_t start = out.size();
          out.insert(out.end(), tag, tag + 4);
          out.insert(out.end(), payload.begin(), payload.end());
          push_be32(out, crc32(out.data() + start, out.size() - start));
        };
        std::vector<uint8_t> ihdr;
        push_be32(ihdr, static_cast<uint32_t>(w));
        push_be32(ihdr, static_cast<uint32_t>(h));
        ihdr.insert(ihdr.end(), {8, 2, 0, 0, 0}); // 8-bit RGB
        push_chunk("IHDR", ihdr);
        std::vector<uint8_t> raw;
        raw.reserve(static_cast<size_t>(h) * (1 + static_cast<size_t>(w) * 3));
        for (int y = 0; y < h; ++y) {
          raw.push_back(0); // filter None
          for (int x = 0; x < w; ++x) {
            raw.push_back(static_cast<uint8_t>((x * 4 + seed * 37) & 0xff));
            raw.push_back(static_cast<uint8_t>((y * 7 + seed * 53) & 0xff));
            raw.push_back(static_cast<uint8_t>(((x + y) * 3 + seed * 19) & 0xff));
          }
        }
        std::vector<uint8_t> z = {0x78, 0x01};
        const uint16_t n = static_cast<uint16_t>(raw.size());
        const uint16_t nn = static_cast<uint16_t>(~n);
        z.push_back(0x01); // final stored block
        z.push_back(n & 0xff); z.push_back((n >> 8) & 0xff);
        z.push_back(nn & 0xff); z.push_back((nn >> 8) & 0xff);
        z.insert(z.end(), raw.begin(), raw.end());
        push_be32(z, adler32(raw.data(), raw.size()));
        push_chunk("IDAT", z);
        push_chunk("IEND", {});
        std::ofstream f(p, std::ios::binary);
        f.write(reinterpret_cast<const char *>(out.data()),
                static_cast<std::streamsize>(out.size()));
        require(f.good());
      };

      const auto initial = sm_live_owned_frames();
      // N1: capabilities & ABI v1
      const auto caps = response(sm_capabilities());
      require(caps["ok"].get<bool>());
      require(caps["value"]["abi"] == 1);
      require(caps["value"].value("linearRasterKeyframesV1", false) == true);
      require(caps["value"].value("continuousSubsegmentDecoderReuseV1", false) == true);

      const auto root =
          std::filesystem::temp_directory_path() /
          ("studio-pec3a-" +
           std::to_string(
               std::chrono::steady_clock::now().time_since_epoch().count()));
      std::filesystem::create_directory(root);
      const auto still_a = root / "still_a.png";
      const auto still_b = root / "still_b.png";
      const auto vid_a = root / "vid_a.mp4";
      const auto vid_b = root / "vid_b.mp4";
      write_png(still_a, 64, 36, 1);
      write_png(still_b, 64, 36, 4);

      auto h = sm_create("pec3a");
      require(h != 0);

      // Generate synthetic 80-frame vid_a and 12-frame vid_b via sm_export.
      auto make_vid = [&](const std::filesystem::path &src,
                          const std::filesystem::path &dst, int frames) {
        J tf = J::array();
        for (int i = 0; i < frames; ++i) {
          tf.push_back({{"translateX", static_cast<double>(i % 16) - 8.0},
                        {"translateY", static_cast<double>((i / 4) % 8) - 4.0},
                        {"scaleX", 1.0},
                        {"scaleY", 1.0},
                        {"rotationDeg", 0.0},
                        {"anchorX", 0.5},
                        {"anchorY", 0.5}});
        }
        J rec = {{"outputPath", dst.string()},
                 {"width", 64},
                 {"height", 36},
                 {"fps", {{"n", 30}, {"d", 1}}},
                 {"frameCount", frames},
                 {"segments",
                  J::array({{{"path", src.string()},
                             {"startFrame", 0},
                             {"frameCount", frames},
                             {"sourceStart", {{"n", "0"}, {"d", 1}}},
                             {"streamIndex", 0},
                             {"transformFrames", tf}}})}};
        const auto r = response(sm_export(h, "pec3a", rec.dump().c_str()));
        require(r["ok"].get<bool>());
      };
      make_vid(still_a, vid_a, 80);
      make_vid(still_b, vid_b, 12);

      // N2: rasterEffectsFrames 0-LSB parity vs sm_preview and vs 1-frame subsegments.
      const J rf = J::array({
          nullptr,
          {{"crop", {{"left", 0.05}, {"top", 0.05}, {"right", 0.95}, {"bottom", 0.95}}}},
          {{"crop", {{"left", 0.1}, {"top", 0.1}, {"right", 0.9}, {"bottom", 0.9}}},
           {"colorBasic", {{"exposureStops", 0.5}, {"contrast", 1.1}, {"saturation", 1.2}}}},
          {{"colorBasic", {{"exposureStops", -0.5}, {"contrast", 0.9}, {"saturation", 0.8}}}},
          {{"crop", {{"left", 0.15}, {"top", 0.05}, {"right", 0.85}, {"bottom", 0.95}}},
           {"colorBasic", {{"exposureStops", 1.0}, {"contrast", 1.25}, {"saturation", 1.4}}}},
          nullptr,
      });
      const std::vector<int> cap_n2 = {0, 2, 4, 5};
      J rec_n2 = {{"outputPath", (root / "n2_frames.mp4").string()},
                  {"width", 64},
                  {"height", 36},
                  {"fps", {{"n", 30}, {"d", 1}}},
                  {"frameCount", 6},
                  {"captureFrames", cap_n2},
                  {"segments",
                   J::array({{{"path", vid_a.string()},
                              {"startFrame", 0},
                              {"frameCount", 6},
                              {"sourceStart", {{"n", "0"}, {"d", 1}}},
                              {"streamIndex", 0},
                              {"rasterEffectsFrames", rf}}})}};
      const auto res_n2 = response(sm_export(h, "pec3a", rec_n2.dump().c_str()));
      require(res_n2["ok"].get<bool>());
      const auto &samples_n2 = res_n2["value"]["preEncoderSamples"];
      require(samples_n2.size() == cap_n2.size());

      for (size_t idx = 0; idx < cap_n2.size(); ++idx) {
        const int f = cap_n2[idx];
        J prev_rec = {{"path", vid_a.string()},
                      {"time", {{"n", std::to_string(f)}, {"d", 30}}},
                      {"indexed", false}};
        if (!rf[f].is_null()) prev_rec["rasterEffects"] = rf[f];
        const auto prev = response(sm_preview(h, "pec3a", prev_rec.dump().c_str()));
        require(prev["ok"].get<bool>());
        require(samples_n2[idx]["rgba"] == prev["value"]["rgba"]);
      }

      // Compare against 6 continuous 1-frame subsegments.
      J sub_segs = J::array();
      for (int f = 0; f < 6; ++f) {
        J seg = {{"path", vid_a.string()},
                 {"startFrame", f},
                 {"frameCount", 1},
                 {"sourceStart", {{"n", std::to_string(f)}, {"d", 30}}},
                 {"streamIndex", 0}};
        if (!rf[f].is_null()) seg["rasterEffects"] = rf[f];
        sub_segs.push_back(seg);
      }
      J rec_n2_sub = {{"outputPath", (root / "n2_sub.mp4").string()},
                      {"width", 64},
                      {"height", 36},
                      {"fps", {{"n", 30}, {"d", 1}}},
                      {"frameCount", 6},
                      {"captureFrames", cap_n2},
                      {"segments", sub_segs}};
      const auto res_n2_sub = response(sm_export(h, "pec3a", rec_n2_sub.dump().c_str()));
      require(res_n2_sub["ok"].get<bool>());
      require(res_n2_sub["value"]["preEncoderSamples"] == samples_n2);

      // N3: orthogonal combination (transformFrames + rasterEffectsFrames + opacityFramesQ16)
      // and secondary rasterEffectsFrames in dissolve transition.
      J tf6 = J::array();
      J op6 = J::array();
      for (int f = 0; f < 6; ++f) {
        tf6.push_back({{"translateX", static_cast<double>(f) * 2.0},
                       {"translateY", -static_cast<double>(f)},
                       {"scaleX", 0.9},
                       {"scaleY", 0.9},
                       {"rotationDeg", static_cast<double>(f) * 3.0},
                       {"anchorX", 0.5},
                       {"anchorY", 0.5}});
        op6.push_back(32768 + f * 6000);
      }
      const std::vector<int> cap_n3 = {0, 2, 5};
      J rec_n3 = {{"outputPath", (root / "n3_ortho.mp4").string()},
                  {"width", 64},
                  {"height", 36},
                  {"fps", {{"n", 30}, {"d", 1}}},
                  {"frameCount", 6},
                  {"captureFrames", cap_n3},
                  {"segments",
                   J::array({{{"path", vid_a.string()},
                              {"startFrame", 0},
                              {"frameCount", 6},
                              {"sourceStart", {{"n", "0"}, {"d", 1}}},
                              {"streamIndex", 0},
                              {"transformFrames", tf6},
                              {"rasterEffectsFrames", rf},
                              {"opacityFramesQ16", op6}}})}};
      const auto res_n3 = response(sm_export(h, "pec3a", rec_n3.dump().c_str()));
      require(res_n3["ok"].get<bool>());
      for (size_t idx = 0; idx < cap_n3.size(); ++idx) {
        const int f = cap_n3[idx];
        J prev_rec = {{"path", vid_a.string()},
                      {"time", {{"n", std::to_string(f)}, {"d", 30}}},
                      {"indexed", false},
                      {"transform2d", tf6[f]},
                      {"opacityQ16", op6[f]}};
        if (!rf[f].is_null()) prev_rec["rasterEffects"] = rf[f];
        const auto prev = response(sm_preview(h, "pec3a", prev_rec.dump().c_str()));
        require(prev["ok"].get<bool>());
        require(res_n3["value"]["preEncoderSamples"][idx]["rgba"] == prev["value"]["rgba"]);
      }

      // Secondary rasterEffectsFrames in dissolve transition
      J mix6 = J::array({0, 13107, 26214, 39321, 52428, 65536});
      const std::vector<int> cap_n3s = {0, 3, 5};
      J rec_n3s = {{"outputPath", (root / "n3_sec.mp4").string()},
                   {"width", 64},
                   {"height", 36},
                   {"fps", {{"n", 30}, {"d", 1}}},
                   {"frameCount", 6},
                   {"captureFrames", cap_n3s},
                   {"segments",
                    J::array({{{"path", vid_a.string()},
                               {"startFrame", 0},
                               {"frameCount", 6},
                               {"sourceStart", {{"n", "0"}, {"d", 1}}},
                               {"streamIndex", 0},
                               {"rasterEffectsFrames", rf},
                               {"mixFramesQ16", mix6},
                               {"secondary",
                                {{"path", vid_b.string()},
                                 {"sourceStart", {{"n", "0"}, {"d", 1}}},
                                 {"streamIndex", 0},
                                 {"rasterEffectsFrames", rf}}}}})}};
      const auto res_n3s = response(sm_export(h, "pec3a", rec_n3s.dump().c_str()));
      require(res_n3s["ok"].get<bool>());
      for (size_t idx = 0; idx < cap_n3s.size(); ++idx) {
        const int f = cap_n3s[idx];
        J sec_prev = {{"path", vid_b.string()},
                      {"time", {{"n", std::to_string(f)}, {"d", 30}}},
                      {"indexed", false}};
        if (!rf[f].is_null()) sec_prev["rasterEffects"] = rf[f];
        J prev_rec = {{"path", vid_a.string()},
                      {"time", {{"n", std::to_string(f)}, {"d", 30}}},
                      {"indexed", false},
                      {"mixQ16", mix6[f]},
                      {"secondary", sec_prev}};
        if (!rf[f].is_null()) prev_rec["rasterEffects"] = rf[f];
        const auto prev = response(sm_preview(h, "pec3a", prev_rec.dump().c_str()));
        require(prev["ok"].get<bool>());
        require(res_n3s["value"]["preEncoderSamples"][idx]["rgba"] == prev["value"]["rgba"]);
      }

      // N4: 80 continuous 1-frame subsegments (decoder reuse), backward jump reset, path switch, still reuse & secondary release.
      J segs80 = J::array();
      for (int f = 0; f < 80; ++f) {
        segs80.push_back({{"path", vid_a.string()},
                          {"startFrame", f},
                          {"frameCount", 1},
                          {"sourceStart", {{"n", std::to_string(f)}, {"d", 30}}},
                          {"streamIndex", 0}});
      }
      const std::vector<int> cap80 = {0, 25, 50, 79};
      J rec80 = {{"outputPath", (root / "n4_80sub.mp4").string()},
                 {"width", 64},
                 {"height", 36},
                 {"fps", {{"n", 30}, {"d", 1}}},
                 {"frameCount", 80},
                 {"captureFrames", cap80},
                 {"segments", segs80}};
      const auto res80 = response(sm_export(h, "pec3a", rec80.dump().c_str()));
      require(res80["ok"].get<bool>());
      J rec80_ref = {{"outputPath", (root / "n4_80ref.mp4").string()},
                     {"width", 64},
                     {"height", 36},
                     {"fps", {{"n", 30}, {"d", 1}}},
                     {"frameCount", 80},
                     {"captureFrames", cap80},
                     {"segments",
                      J::array({{{"path", vid_a.string()},
                                 {"startFrame", 0},
                                 {"frameCount", 80},
                                 {"sourceStart", {{"n", "0"}, {"d", 1}}},
                                 {"streamIndex", 0}}})}};
      const auto res80_ref = response(sm_export(h, "pec3a", rec80_ref.dump().c_str()));
      require(res80_ref["ok"].get<bool>());
      require(res80["value"]["preEncoderSamples"] == res80_ref["value"]["preEncoderSamples"]);

      // Backward jump on same file + path switch
      J rec_back = {{"outputPath", (root / "n4_back.mp4").string()},
                    {"width", 64},
                    {"height", 36},
                    {"fps", {{"n", 30}, {"d", 1}}},
                    {"frameCount", 12},
                    {"captureFrames", J::array({0, 4, 7, 9})},
                    {"segments",
                     J::array({
                         {{"path", vid_a.string()},
                          {"startFrame", 0},
                          {"frameCount", 4},
                          {"sourceStart", {{"n", "10"}, {"d", 30}}},
                          {"streamIndex", 0}},
                         {{"path", vid_a.string()},
                          {"startFrame", 4},
                          {"frameCount", 4},
                          {"sourceStart", {{"n", "2"}, {"d", 30}}},
                          {"streamIndex", 0}},
                         {{"path", vid_b.string()},
                          {"startFrame", 8},
                          {"frameCount", 4},
                          {"sourceStart", {{"n", "1"}, {"d", 30}}},
                          {"streamIndex", 0}},
                     })}};
      const auto res_back = response(sm_export(h, "pec3a", rec_back.dump().c_str()));
      require(res_back["ok"].get<bool>());
      const std::vector<std::pair<std::string, int>> back_checks = {
          {vid_a.string(), 10}, {vid_a.string(), 2}, {vid_a.string(), 5}, {vid_b.string(), 2}};
      for (size_t idx = 0; idx < back_checks.size(); ++idx) {
        J prev_rec = {{"path", back_checks[idx].first},
                      {"time", {{"n", std::to_string(back_checks[idx].second)}, {"d", 30}}},
                      {"indexed", false}};
        const auto prev = response(sm_preview(h, "pec3a", prev_rec.dump().c_str()));
        require(prev["ok"].get<bool>());
        require(res_back["value"]["preEncoderSamples"][idx]["rgba"] == prev["value"]["rgba"]);
      }

      // Still image continuous subsegments + secondary release on subsequent non-transition segment
      J still_segs = J::array();
      for (int f = 0; f < 4; ++f) {
        still_segs.push_back({{"path", still_a.string()},
                              {"startFrame", f},
                              {"frameCount", 1},
                              {"sourceStart", {{"n", "0"}, {"d", 1}}},
                              {"streamIndex", 0},
                              {"rasterEffects", {{"colorBasic", {{"exposureStops", 0.2 * f}, {"contrast", 1.0}, {"saturation", 1.0}}}}}});
      }
      still_segs.push_back({{"path", still_a.string()},
                            {"startFrame", 4},
                            {"frameCount", 2},
                            {"sourceStart", {{"n", "0"}, {"d", 1}}},
                            {"streamIndex", 0},
                            {"mixFramesQ16", J::array({16384, 49152})},
                            {"secondary", {{"path", still_b.string()}, {"sourceStart", {{"n", "0"}, {"d", 1}}}, {"streamIndex", 0}}}});
      still_segs.push_back({{"path", still_a.string()},
                            {"startFrame", 6},
                            {"frameCount", 2},
                            {"sourceStart", {{"n", "0"}, {"d", 1}}},
                            {"streamIndex", 0}});
      J rec_still = {{"outputPath", (root / "n4_still.mp4").string()},
                     {"width", 64},
                     {"height", 36},
                     {"fps", {{"n", 30}, {"d", 1}}},
                     {"frameCount", 8},
                     {"segments", still_segs}};
      require(response(sm_export(h, "pec3a", rec_still.dump().c_str()))["ok"].get<bool>());

      // N5: Fail-Closed validation
      auto expect_err = [&](J seg, const char *code) {
        J r = {{"outputPath", (root / "n5_err.mp4").string()},
               {"width", 64},
               {"height", 36},
               {"fps", {{"n", 30}, {"d", 1}}},
               {"frameCount", 2},
               {"segments", J::array({seg})}};
        const auto resp = response(sm_export(h, "pec3a", r.dump().c_str()));
        require(!resp["ok"].get<bool>());
        require(resp["code"] == code);
      };
      J base_seg = {{"path", vid_a.string()},
                    {"startFrame", 0},
                    {"frameCount", 2},
                    {"sourceStart", {{"n", "0"}, {"d", 1}}},
                    {"streamIndex", 0}};
      {
        auto s = base_seg;
        s["rasterEffects"] = {{"colorBasic", {{"exposureStops", 0.5}, {"contrast", 1.0}, {"saturation", 1.0}}}};
        s["rasterEffectsFrames"] = J::array({nullptr, nullptr});
        expect_err(s, "RASTER_SCHEDULE_RANGE");
      }
      {
        auto s = base_seg;
        s["rasterEffectsFrames"] = J::array({nullptr});
        expect_err(s, "RASTER_SCHEDULE_RANGE");
      }
      {
        auto s = base_seg;
        s["rasterEffectsFrames"] = "bad";
        expect_err(s, "RASTER_SCHEDULE_RANGE");
      }
      {
        auto s = base_seg;
        s["rasterEffectsFrames"] = J::array({nullptr, {{"crop", {{"left", 0.6}, {"top", 0.0}, {"right", 0.4}, {"bottom", 1.0}}}}});
        expect_err(s, "CROP_RANGE");
      }
      {
        auto s = base_seg;
        s["rasterEffectsFrames"] = J::array({nullptr, {{"colorBasic", {{"exposureStops", 9.0}, {"contrast", 1.0}, {"saturation", 1.0}}}}});
        expect_err(s, "COLOR_BASIC_RANGE");
      }
      {
        auto s = base_seg;
        s["rasterEffectsFrames"] = J::array({nullptr, {{"blur", J::object()}}});
        expect_err(s, "UNSUPPORTED_EDIT_TECHNIQUE");
      }
      {
        auto s = base_seg;
        s["rasterEffectsFrames"] = J::array({nullptr, J::object()});
        expect_err(s, "RASTER_PARAMETERS_UNSUPPORTED");
      }
      {
        auto s = base_seg;
        s["mixFramesQ16"] = J::array({0, 65536});
        s["secondary"] = {{"path", vid_b.string()},
                          {"sourceStart", {{"n", "0"}, {"d", 1}}},
                          {"streamIndex", 0},
                          {"rasterEffects", {{"colorBasic", {{"exposureStops", 0.1}, {"contrast", 1.0}, {"saturation", 1.0}}}}},
                          {"rasterEffectsFrames", J::array({nullptr, nullptr})}};
        expect_err(s, "RASTER_SCHEDULE_RANGE");
      }

      // Cancel path leak check with rasterEffectsFrames
      {
        auto hc = sm_create("pec3a-cancel");
        J rf80 = J::array();
        for (int f = 0; f < 80; ++f) {
          rf80.push_back({{"colorBasic", {{"exposureStops", -1.0 + 2.0 * f / 79.0}, {"contrast", 1.1}, {"saturation", 1.1}}}});
        }
        J rec_c = {{"outputPath", (root / "n5_cancel.mp4").string()},
                   {"width", 64},
                   {"height", 36},
                   {"fps", {{"n", 30}, {"d", 1}}},
                   {"frameCount", 120000},
                   {"segments",
                    J::array({{{"path", vid_a.string()},
                               {"startFrame", 0},
                               {"frameCount", 80},
                               {"sourceStart", {{"n", "0"}, {"d", 1}}},
                               {"streamIndex", 0},
                               {"rasterEffectsFrames", rf80}}})}};
        std::atomic<bool> done = false;
        J res_c;
        std::thread work([&] {
          res_c = response(sm_export(hc, "pec3a-cancel", rec_c.dump().c_str()));
          done = true;
        });
        const auto lim = std::chrono::steady_clock::now() + std::chrono::seconds(8);
        while (!done && sm_rendered_video_frames(hc, "pec3a-cancel") < 1 &&
               std::chrono::steady_clock::now() < lim)
          std::this_thread::yield();
        sm_cancel(hc, "pec3a-cancel");
        work.join();
        require(sm_close(hc, "pec3a-cancel") == 0);
        require(res_c["code"] == "CANCELED");
      }

      require(sm_close(h, "pec3a") == 0);
      require(sm_live_owned_frames() == initial);
      std::filesystem::remove_all(root);
    } else
      throw std::runtime_error("unknown test");
    require(fds() == before);
    std::cout << test << ": PASS; fd delta=0\n";
    return 0;
  } catch (const std::exception &e) {
    std::cerr << e.what() << "\n";
    return 1;
  }
}
