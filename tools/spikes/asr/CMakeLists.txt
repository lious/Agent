cmake_minimum_required(VERSION 3.16)
project(studio_whisper_run LANGUAGES CXX)

set(WHISPER_ROOT "/workspace/toolchains/whisper.cpp" CACHE PATH "Official pinned whisper.cpp tree (v1.9.6)")
set(WHISPER_BUILD "${WHISPER_ROOT}/build" CACHE PATH "Official whisper.cpp build directory")

add_executable(studio-whisper-run whisper_run.cpp)
target_compile_features(studio-whisper-run PRIVATE cxx_std_17)
target_include_directories(studio-whisper-run PRIVATE
  "${WHISPER_ROOT}/include"
  "${WHISPER_ROOT}/ggml/include")
target_link_directories(studio-whisper-run PRIVATE "${WHISPER_BUILD}/bin")
target_link_libraries(studio-whisper-run PRIVATE whisper ggml ggml-cpu ggml-base)
set_target_properties(studio-whisper-run PROPERTIES
  BUILD_RPATH "${WHISPER_BUILD}/bin"
  INSTALL_RPATH "${WHISPER_BUILD}/bin")

add_executable(word_forced_align_test word_forced_align_test.cpp)
target_compile_features(word_forced_align_test PRIVATE cxx_std_17)
