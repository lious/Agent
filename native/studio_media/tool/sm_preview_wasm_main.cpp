#include "studio_media.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <nlohmann/json.hpp>

int main(int argc, char **argv) {
  if (argc < 4) {
    std::fprintf(stderr,
                 "usage: %s <input_abs_path> <time_n>/<time_d> <rgba_out_path>\n",
                 argv[0]);
    return 2;
  }
  const char *ns = "wasm-verify";
  const uint64_t handle = sm_create(ns);
  if (!handle) {
    std::fprintf(stderr, "sm_create failed\n");
    return 1;
  }
  std::string td = argv[2];
  const auto slash = td.find('/');
  std::string n = "0";
  int d = 1;
  if (slash == std::string::npos) {
    n = td;
  } else {
    n = td.substr(0, slash);
    d = std::stoi(td.substr(slash + 1));
  }
  nlohmann::json recipe = {
      {"path", argv[1]},
      {"time", {{"n", n}, {"d", d}}},
      {"indexed", true},
  };
  const auto recipe_s = recipe.dump();
  char *resp = sm_preview(handle, ns, recipe_s.c_str());
  if (!resp) {
    std::fprintf(stderr, "sm_preview null\n");
    sm_close(handle, ns);
    return 1;
  }
  nlohmann::json j = nlohmann::json::parse(resp);
  sm_string_free(resp);
  if (!j.value("ok", false)) {
    std::fprintf(stderr, "sm_preview error: %s\n", j.dump().c_str());
    sm_close(handle, ns);
    return 1;
  }
  const auto &v = j["value"];
  const int w = v["width"].get<int>();
  const int hgt = v["height"].get<int>();
  const auto &rgba = v["rgba"];
  FILE *f = std::fopen(argv[3], "wb");
  if (!f) {
    std::perror("fopen rgba");
    sm_close(handle, ns);
    return 1;
  }
  for (const auto &b : rgba) {
    unsigned char c = static_cast<unsigned char>(b.get<int>());
    std::fwrite(&c, 1, 1, f);
  }
  std::fclose(f);
  nlohmann::json meta = {{"width", w},
                         {"height", hgt},
                         {"bytes", rgba.size()},
                         {"pts", v.value("pts", "")},
                         {"startPts", v.value("startPts", "")}};
  std::printf("%s\n", meta.dump().c_str());
  sm_close(handle, ns);
  return 0;
}
