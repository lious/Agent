// Local PulseAudio asynchronous service adapter. No wall-clock interpolation or
// submitted-sample clock. Own mainloop thread; fixed ring and bounded server
// queue.
struct PulsePlayback {
  static constexpr size_t ring_frames = 8192;
  J recipe;
  std::atomic<bool> paused{false}, stopping{false};
  std::thread worker;
  std::mutex snapshot_mutex;
  J snapshot;
  int fd = -1;
  int64_t total = 0, base = 0, read_frames = 0, submitted = 0, presented = 0;
  const int64_t resume_discarded_tail;
  uint64_t epoch, updates = 0, underflows = 0, latency_usec = 0;
  uint64_t max_loop_gap_usec = 0;
  bool latency_valid = false, latency_negative = false;
  size_t head = 0, size = 0, high = 0;
  std::array<float, ring_frames * 2> ring{};
  pa_mainloop *loop = nullptr;
  pa_context *context = nullptr;
  pa_stream *stream = nullptr;
  std::chrono::steady_clock::time_point last_timing{}, cork_started{};
  bool timing_valid = false, cork_pending = false, drain_pending = false,
       drained = false;
  int64_t underflow_index = -1;
  int64_t writable_at_underflow = -1;
  int64_t uncork_target_frames = 0;
  int64_t submitted_at_uncork = -1;
  std::chrono::steady_clock::time_point stream_ready_at{};
  bool has_stream_ready_at = false;
  int64_t uncork_prefill_elapsed_usec = -1;
  bool initial_uncork_requested = false;
  uint64_t event_sources_dispatched = 0;
  uint64_t write_callbacks_dispatched = 0;
  std::string fault, actual_sink;
  explicit PulsePlayback(const J &r, uint64_t gen, int64_t discarded_tail = -1)
      : recipe(r), resume_discarded_tail(discarded_tail), epoch(gen) {
    if (!r.at("sampleCount").is_number_integer() ||
        (r.contains("startSample") && !r["startSample"].is_number_integer()))
      throw Error("PLAYBACK_RANGE");
    const auto path = r.at("path").get<std::string>();
    total = r.at("sampleCount").get<int64_t>();
    base = r.value("startSample", int64_t{0});
    // Align with Dart prepareAudioMaxSampleCount (8h @ 48k); keep resource top.
    if (total < 1 || total > 8LL * 3600 * 48000 || base < 0 || base >= total)
      throw Error("PLAYBACK_RANGE");
    auto sink = r.value("sink", std::string{});
    if (sink.size() > 128 ||
        sink.find_first_not_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTU"
                               "VWXYZ0123456789._-") != std::string::npos)
      throw Error("AUDIO_SINK_NAME");
    if (!std::filesystem::path(path).is_absolute())
      throw Error("LOCAL_FILE_REQUIRED");
    paused.store(r.value("paused", false));
    presented = base;
    snapshot = {{"state", "connecting"},
                {"epoch", epoch},
                {"presentedSample", base},
                {"clockValid", false}};
    fd = ::open(path.c_str(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    struct stat st {};
    if (fd < 0 || fstat(fd, &st) || !S_ISREG(st.st_mode) ||
        st.st_size != total * 8) {
      if (fd >= 0)
        ::close(fd);
      throw Error("PLAYBACK_PCM_FILE");
    }
    try {
      worker = std::thread([this] { run(); });
    } catch (...) {
      ::close(fd);
      throw;
    }
  }
  ~PulsePlayback() {
    stopping.store(true);
    if (worker.joinable())
      worker.join();
    if (fd >= 0)
      ::close(fd);
  }
  J status() {
    std::lock_guard guard(snapshot_mutex);
    return snapshot;
  }
  void publish(const std::string &state) {
    const auto *attr = stream ? pa_stream_get_buffer_attr(stream) : nullptr;
    J j = {{"state", state},
           {"epoch", epoch},
           {"presentedSample", presented},
           {"sampleCount", total},
           {"submittedSamples", submitted},
           {"baseSample", base},
           {"clockValid", timing_valid},
           {"clockSource", "pulse-service-noninterpolated"},
           {"pumpPolicy", "pulse-event-poll-max2000us"},
           {"eventSourcesDispatched", event_sources_dispatched},
           {"writeCallbacksDispatched", write_callbacks_dispatched},
           {"uncorkPrebufferTargetFrames", uncork_target_frames},
           {"submittedAtUncorkFrames", submitted_at_uncork},
           {"uncorkPrefillElapsedUsec", uncork_prefill_elapsed_usec},
           {"timingUpdates", updates},
           {"lastServiceLatencyUsec", latency_usec},
           {"serviceLatencyValid", latency_valid},
           {"serviceLatencyNegative", latency_negative},
           {"ringFrames", size},
           {"ringCapacityFrames", ring_frames},
           {"ringHighWaterFrames", high},
           {"resumeDiscardedUnconfirmedFrames",
            std::max<int64_t>(0, resume_discarded_tail)},
           {"resumeRebuilt", resume_discarded_tail >= 0},
           {"serverMaxBytes", attr ? attr->maxlength : 0},
           {"serverTargetBytes", attr ? attr->tlength : 0},
           {"serverMinRequestBytes", attr ? attr->minreq : 0},
           {"underflowIndexBytes", underflow_index},
           {"writableBytesAtUnderflow", writable_at_underflow},
           {"serverPrebufferBytes", attr ? attr->prebuf : 0},
           {"maxWorkerLoopGapUsec", max_loop_gap_usec},
           {"underruns", underflows},
           {"discontinuity", !fault.empty()},
           {"reason", fault},
           {"unconfirmedTailSamples",
            fault.empty() ? 0 : base + submitted - presented},
           {"sink", actual_sink},
           {"physicalPresentationVerified", false}};
    std::lock_guard guard(snapshot_mutex);
    snapshot = std::move(j);
  }
  static void timing(pa_stream *s, int success, void *p) {
    auto &self = *static_cast<PulsePlayback *>(p);
    pa_usec_t us = 0;
    const auto *info = pa_stream_get_timing_info(s);
    if (!success || !info || info->read_index_corrupt ||
        pa_stream_get_time(s, &us) < 0) {
      self.timing_valid = false;
      return;
    }
    const auto frames = static_cast<int64_t>(us / 1000000) * 48000 +
                        static_cast<int64_t>(us % 1000000) * 48000 / 1000000;
    const auto candidate = self.base + std::min(frames, self.submitted);
    if (candidate < self.presented) {
      self.fault = "clock-discontinuity";
      return;
    }
    int negative = 0;
    pa_usec_t latency = 0;
    self.latency_valid = pa_stream_get_latency(s, &latency, &negative) == 0;
    if (self.latency_valid) {
      self.latency_usec = latency;
      self.latency_negative = negative != 0;
    }
    self.presented = std::min(self.total, candidate);
    self.timing_valid = true;
    self.last_timing = std::chrono::steady_clock::now();
    ++self.updates;
  }
  static void corked(pa_stream *, int success, void *p) {
    auto &s = *static_cast<PulsePlayback *>(p);
    s.cork_pending = false;
    if (!success)
      s.fault = "cork-failed";
  }
  static void drain(pa_stream *, int success, void *p) {
    auto &s = *static_cast<PulsePlayback *>(p);
    if (success)
      s.drained = true;
    else
      s.fault = "drain-failed";
  }
  static void underflow(pa_stream *stream, void *p) {
    auto &s = *static_cast<PulsePlayback *>(p);
    if (s.base + s.submitted < s.total) {
      ++s.underflows;
      s.underflow_index = pa_stream_get_underflow_index(stream);
      const auto available = pa_stream_writable_size(stream);
      if (available != static_cast<size_t>(-1) &&
          available <= static_cast<size_t>(INT64_MAX))
        s.writable_at_underflow = static_cast<int64_t>(available);
      s.fault = "underrun";
    }
  }
  static void suspended(pa_stream *stream, void *p) {
    if (pa_stream_is_suspended(stream) > 0)
      static_cast<PulsePlayback *>(p)->fault = "device-lost";
  }
  static void moved(pa_stream *, void *p) {
    static_cast<PulsePlayback *>(p)->fault = "device-moved";
  }
  bool fill_ring() noexcept {
    while (size < ring_frames && base + read_frames < total) {
      const size_t tail = (head + size) % ring_frames,
                   n = std::min(
                       {size_t(1024), ring_frames - size, ring_frames - tail,
                        static_cast<size_t>(total - base - read_frames)});
      const auto got =
          pread(fd, ring.data() + tail * 2, n * 8, (base + read_frames) * 8);
      if (got != static_cast<ssize_t>(n * 8)) {
        fault = "PLAYBACK_PCM_READ";
        return false;
      }
      for (size_t i = 0; i < n * 2; ++i) {
        if (!std::isfinite(ring[tail * 2 + i])) {
          fault = "NONFINITE_PCM";
          return false;
        }
      }
      read_frames += n;
      size += n;
      high = std::max(high, size);
    }
    return true;
  }
  bool pump_writable(size_t max_batches) noexcept {
    for (size_t batch = 0; batch < max_batches && size; ++batch) {
      const auto avail = pa_stream_writable_size(stream);
      if (avail == static_cast<size_t>(-1)) {
        fault = "AUDIO_WRITE_SIZE";
        return false;
      }
      const size_t n =
          std::min({size_t(1024), size, ring_frames - head, avail / 8});
      if (!n)
        break;
      if (pa_stream_write(stream, ring.data() + head * 2, n * 8, nullptr, 0,
                          PA_SEEK_RELATIVE) < 0) {
        fault = "AUDIO_WRITE";
        return false;
      }
      head = (head + n) % ring_frames;
      size -= n;
      submitted += n;
    }
    return true;
  }
  static void write_ready(pa_stream *s_stream, size_t nbytes,
                          void *p) noexcept {
    auto &self = *static_cast<PulsePlayback *>(p);
    ++self.write_callbacks_dispatched;
    if (self.stopping.load() || !self.fault.empty() || nbytes == 0 ||
        !self.stream || pa_stream_get_state(s_stream) != PA_STREAM_READY)
      return;
    if (!self.fill_ring())
      return;
    const size_t batches = std::max<size_t>(
        1, std::min<size_t>(8, (nbytes + 1024 * 8 - 1) / (1024 * 8)));
    self.pump_writable(batches);
  }
  void run() noexcept {
    try {
      const char *configured = std::getenv("PULSE_SERVER"),
                 *runtime = std::getenv("XDG_RUNTIME_DIR");
      const std::string server =
          configured ? configured
          : runtime  ? std::string("unix:") + runtime + "/pulse/native"
                     : "";
      if (!server.starts_with("unix:/") ||
          server.find_first_of("\n\r \t;{},") != std::string::npos ||
          server.find(':', 5) != std::string::npos)
        throw Error("LOCAL_AUDIO_SERVICE_REQUIRED");
      loop = pa_mainloop_new();
      if (!loop)
        throw Error("AUDIO_ALLOCATION");
      context =
          pa_context_new(pa_mainloop_get_api(loop), "Studio local timeline");
      if (!context)
        throw Error("AUDIO_ALLOCATION");
      if (pa_context_connect(context, server.c_str(), PA_CONTEXT_NOAUTOSPAWN,
                             nullptr) < 0)
        throw Error("AUDIO_SERVICE_UNAVAILABLE");
      auto deadline =
               std::chrono::steady_clock::now() + std::chrono::seconds(5),
           next_update = std::chrono::steady_clock::now();
      auto previous_loop = std::chrono::steady_clock::now();
      while (!stopping.load()) {
        const auto loop_now = std::chrono::steady_clock::now();
        max_loop_gap_usec =
            std::max(max_loop_gap_usec,
                     static_cast<uint64_t>(
                         std::chrono::duration_cast<std::chrono::microseconds>(
                             loop_now - previous_loop)
                             .count()));
        previous_loop = loop_now;
        // Wait for actual I/O readiness, up to the original2ms control cadence.
        // A nonblocking iterate followed by an unconditional sleep delayed even
        // already-ready socket/deferred work. This is scheduling, NEVER clock.
        if (pa_mainloop_prepare(loop, 2000) < 0 || pa_mainloop_poll(loop) < 0)
          throw Error("AUDIO_SERVICE_LOST");
        const int dispatched = pa_mainloop_dispatch(loop);
        if (dispatched < 0)
          throw Error("AUDIO_SERVICE_LOST");
        event_sources_dispatched += static_cast<uint64_t>(dispatched);
        auto cs = pa_context_get_state(context);
        if (!PA_CONTEXT_IS_GOOD(cs))
          throw Error("AUDIO_SERVICE_LOST");
        if (cs == PA_CONTEXT_READY && !stream) {
          pa_sample_spec spec{PA_SAMPLE_FLOAT32LE, 48000, 2};
          stream = pa_stream_new(context, "Timeline PCM", &spec, nullptr);
          if (!stream)
            throw Error("AUDIO_STREAM_CREATE");
          pa_stream_set_write_callback(stream, write_ready, this);
          pa_stream_set_underflow_callback(stream, underflow, this);
          pa_stream_set_suspended_callback(stream, suspended, this);
          pa_stream_set_moved_callback(stream, moved, this);
          pa_buffer_attr attr{4096 * 8, 2048 * 8, 1024 * 8, 1024 * 8,
                              static_cast<uint32_t>(-1)};
          const auto sink = recipe.value("sink", std::string{});
          if (pa_stream_connect_playback(
                  stream, sink.empty() ? nullptr : sink.c_str(), &attr,
                  static_cast<pa_stream_flags_t>(
                      PA_STREAM_START_CORKED | PA_STREAM_AUTO_TIMING_UPDATE |
                      PA_STREAM_ADJUST_LATENCY | PA_STREAM_DONT_MOVE),
                  nullptr, nullptr) < 0)
            throw Error("AUDIO_SINK_UNAVAILABLE");
        }
        if (stream && pa_stream_get_state(stream) == PA_STREAM_READY) {
          if (!has_stream_ready_at) {
            stream_ready_at = std::chrono::steady_clock::now();
            has_stream_ready_at = true;
          }
          const auto *attr = pa_stream_get_buffer_attr(stream);
          if (!attr || attr->maxlength > 4096 * 8)
            throw Error("AUDIO_QUEUE_LIMIT");
          auto name = pa_stream_get_device_name(stream);
          if (name)
            actual_sink = name;
          if (!fault.empty())
            throw Error(fault);
          if (updates == 0 && std::chrono::steady_clock::now() > deadline)
            throw Error("CLOCK_TIMING_UNAVAILABLE");
          if (cork_pending && std::chrono::steady_clock::now() - cork_started >
                                  std::chrono::seconds(2))
            throw Error("AUDIO_CORK_TIMEOUT");
          if (updates > 0 && std::chrono::steady_clock::now() - last_timing >
                                 std::chrono::milliseconds(500))
            throw Error("clock-stale");
          if (drained) {
            presented = total;
            timing_valid = true;
            publish("finished");
            break;
          }
          if (!fill_ring() || !pump_writable(4))
            throw Error(fault);
          const int64_t remaining_total = total - base;
          const int64_t target_cap =
              std::min<int64_t>(attr->tlength / 8, attr->maxlength / 8);
          uncork_target_frames =
              std::max<int64_t>(1, std::min<int64_t>(target_cap, remaining_total));
          const bool want_paused = paused.load();
          const bool is_corked = pa_stream_is_corked(stream) > 0;
          const bool prefill_ready =
              submitted >= uncork_target_frames || base + submitted == total;
          if (!cork_pending && is_corked != want_paused &&
              (want_paused || initial_uncork_requested || prefill_ready)) {
            if (!want_paused && !initial_uncork_requested) {
              initial_uncork_requested = true;
              submitted_at_uncork = submitted;
              if (has_stream_ready_at) {
                uncork_prefill_elapsed_usec = std::max<int64_t>(
                    0, std::chrono::duration_cast<std::chrono::microseconds>(
                           std::chrono::steady_clock::now() - stream_ready_at)
                           .count());
              }
            }
            cork_pending = true;
            cork_started = std::chrono::steady_clock::now();
            auto *op =
                pa_stream_cork(stream, want_paused ? 1 : 0, corked, this);
            if (!op)
              throw Error("AUDIO_CORK");
            pa_operation_unref(op);
          }
          if (base + submitted == total && !drain_pending && !paused.load()) {
            drain_pending = true;
            auto *op = pa_stream_drain(stream, drain, this);
            if (!op)
              throw Error("AUDIO_DRAIN");
            pa_operation_unref(op);
          }
          if (std::chrono::steady_clock::now() >= next_update) {
            auto *op = pa_stream_update_timing_info(stream, timing, this);
            if (op)
              pa_operation_unref(op);
            next_update = std::chrono::steady_clock::now() +
                          std::chrono::milliseconds(20);
          }
          publish(cork_pending                      ? "transition"
                  : pa_stream_is_corked(stream) > 0 ? "paused"
                                                    : "playing");
        } else if (stream && !PA_STREAM_IS_GOOD(pa_stream_get_state(stream)))
          throw Error("AUDIO_DEVICE_LOST");
        else if (std::chrono::steady_clock::now() > deadline)
          throw Error("AUDIO_CONNECT_TIMEOUT");
      }
    } catch (const std::exception &e) {
      fault = e.what();
      timing_valid = false;
      publish("interrupted");
    }
    if (stream) {
      pa_stream_disconnect(stream);
      pa_stream_unref(stream);
      stream = nullptr;
    }
    if (context) {
      pa_context_disconnect(context);
      pa_context_unref(context);
      context = nullptr;
    }
    if (loop) {
      pa_mainloop_free(loop);
      loop = nullptr;
    }
  }
};
