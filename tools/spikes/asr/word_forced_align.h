// Word-level energy forced alignment for the official Linux whisper.cpp
// run path (Increment 4.47 / ADR 0330). Aligns the recognized word
// sequence to speech islands in the same 16 kHz mono f32[-1,1] window.
// This is not human alignment of natural speech and does not invent
// word times that were not produced by the recognizer.
#pragma once

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <string>
#include <vector>

namespace studio_asr {

constexpr int kAlignSampleRate = 16000;
constexpr int kAlignFrameSamples = 160;       // 10 ms
constexpr int kAlignMinIslandFrames = 8;      // 80 ms
constexpr int kAlignMergeGapFrames = 12;      // 120 ms
constexpr int kAlignMergeToMatchMs = 200;
constexpr float kAlignAbsMinRms = 0.0015f;
constexpr float kAlignPeakFraction = 0.03f;
constexpr float kAlignNearSilencePeak = 0.003f;

struct SpeechIsland {
    int t0Ms = 0;
    int t1Ms = 0;
};

struct WordPrior {
    std::string text;
    int rawT0Ms = 0;
    int rawT1Ms = 0;
};

struct AlignedWord {
    std::string text;
    int t0Ms = 0;
    int t1Ms = 0;
    int rawT0Ms = 0;
    int rawT1Ms = 0;
    bool fromIsland = false;
};

inline int frameToMs(int frame) {
    return frame * 10;
}

inline std::vector<SpeechIsland> detectSpeechIslands(
    const float* pcm,
    int nSamples,
    int sampleRate = kAlignSampleRate) {
    std::vector<SpeechIsland> islands;
    if (pcm == nullptr || nSamples <= 0 || sampleRate <= 0) return islands;

    const int frameSamples = std::max(1, (kAlignFrameSamples * sampleRate) / kAlignSampleRate);
    const int nFrames = (nSamples + frameSamples - 1) / frameSamples;
    std::vector<float> rms(static_cast<size_t>(nFrames), 0.0f);
    float peak = 0.0f;
    for (int f = 0; f < nFrames; ++f) {
        const int start = f * frameSamples;
        const int end = std::min(nSamples, start + frameSamples);
        double acc = 0.0;
        const int n = end - start;
        if (n <= 0) continue;
        for (int i = start; i < end; ++i) {
            const double s = pcm[i];
            acc += s * s;
        }
        const float value = static_cast<float>(std::sqrt(acc / static_cast<double>(n)));
        rms[static_cast<size_t>(f)] = value;
        if (value > peak) peak = value;
    }
    if (peak < kAlignNearSilencePeak) return islands;

    const float thresh = std::max(kAlignAbsMinRms, kAlignPeakFraction * peak);
    std::vector<std::pair<int, int>> regions;
    bool inSpeech = false;
    int start = 0;
    for (int f = 0; f < nFrames; ++f) {
        const bool speech = rms[static_cast<size_t>(f)] >= thresh;
        if (speech && !inSpeech) {
            start = f;
            inSpeech = true;
        } else if (!speech && inSpeech) {
            regions.push_back({start, f});
            inSpeech = false;
        }
    }
    if (inSpeech) regions.push_back({start, nFrames});

    std::vector<std::pair<int, int>> merged;
    for (const auto& region : regions) {
        if (merged.empty()) {
            merged.push_back(region);
            continue;
        }
        if (region.first - merged.back().second <= kAlignMergeGapFrames) {
            merged.back().second = region.second;
        } else {
            merged.push_back(region);
        }
    }

    const int durationMs = static_cast<int>((static_cast<long long>(nSamples) * 1000) / sampleRate);
    for (const auto& region : merged) {
        if (region.second - region.first < kAlignMinIslandFrames) continue;
        SpeechIsland island;
        island.t0Ms = frameToMs(region.first);
        island.t1Ms = std::min(durationMs, frameToMs(region.second));
        if (island.t1Ms > island.t0Ms) islands.push_back(island);
    }
    return islands;
}

inline int letterWeight(const std::string& text) {
    int n = 0;
    for (unsigned char c : text) {
        if (c > 32) ++n;
    }
    return std::max(1, n);
}

inline void applyIslandToWords(
    std::vector<AlignedWord>& words,
    int begin,
    int end,
    const SpeechIsland& island) {
    const int count = end - begin;
    if (count <= 0) return;
    if (count == 1) {
        words[static_cast<size_t>(begin)].t0Ms = island.t0Ms;
        words[static_cast<size_t>(begin)].t1Ms = island.t1Ms;
        words[static_cast<size_t>(begin)].fromIsland = true;
        return;
    }

    // Prefer the recognizer's relative token times when they already
    // sit inside the island and stay monotonic. Otherwise split the
    // island in proportion to raw duration or letter weight.
    bool rawUsable = true;
    int prev = island.t0Ms - 1;
    for (int i = begin; i < end; ++i) {
        const auto& w = words[static_cast<size_t>(i)];
        if (w.rawT0Ms < island.t0Ms || w.rawT1Ms > island.t1Ms || w.rawT1Ms <= w.rawT0Ms || w.rawT0Ms < prev) {
            rawUsable = false;
            break;
        }
        prev = w.rawT0Ms;
    }
    if (rawUsable) {
        for (int i = begin; i < end; ++i) {
            auto& w = words[static_cast<size_t>(i)];
            w.t0Ms = w.rawT0Ms;
            w.t1Ms = w.rawT1Ms;
            w.fromIsland = true;
        }
        return;
    }

    std::vector<int> weights(static_cast<size_t>(count), 1);
    int total = 0;
    for (int i = 0; i < count; ++i) {
        const auto& w = words[static_cast<size_t>(begin + i)];
        const int rawDur = std::max(0, w.rawT1Ms - w.rawT0Ms);
        weights[static_cast<size_t>(i)] = std::max(rawDur, letterWeight(w.text) * 40);
        total += weights[static_cast<size_t>(i)];
    }
    const int span = std::max(1, island.t1Ms - island.t0Ms);
    int cursor = island.t0Ms;
    int used = 0;
    for (int i = 0; i < count; ++i) {
        auto& w = words[static_cast<size_t>(begin + i)];
        const int slice = (i + 1 == count)
            ? (island.t1Ms - cursor)
            : std::max(10, static_cast<int>((static_cast<long long>(weights[static_cast<size_t>(i)]) * span) / total));
        w.t0Ms = cursor;
        w.t1Ms = (i + 1 == count) ? island.t1Ms : std::min(island.t1Ms, cursor + slice);
        if (w.t1Ms <= w.t0Ms) w.t1Ms = std::min(island.t1Ms, w.t0Ms + 10);
        w.fromIsland = true;
        cursor = w.t1Ms;
        used += slice;
        (void)used;
    }
}

inline void dropOrMergeIslands(std::vector<SpeechIsland>& islands, int wordCount) {
    if (wordCount <= 0) return;
    auto smallestGap = [](const std::vector<SpeechIsland>& cur) -> int {
        int best = -1;
        int bestGap = 0;
        for (int i = 0; i + 1 < static_cast<int>(cur.size()); ++i) {
            const int gap = cur[static_cast<size_t>(i) + 1].t0Ms - cur[static_cast<size_t>(i)].t1Ms;
            if (best < 0 || gap < bestGap) {
                best = i;
                bestGap = gap;
            }
        }
        return best;
    };
    while (static_cast<int>(islands.size()) > wordCount) {
        const int idx = smallestGap(islands);
        if (idx < 0) break;
        const int gap = islands[static_cast<size_t>(idx) + 1].t0Ms - islands[static_cast<size_t>(idx)].t1Ms;
        if (gap <= kAlignMergeToMatchMs && gap >= 0) {
            islands[static_cast<size_t>(idx)].t1Ms = islands[static_cast<size_t>(idx) + 1].t1Ms;
            islands.erase(islands.begin() + idx + 1);
            continue;
        }
        // Drop the shortest remaining island (likely a brief noise burst).
        int shortest = 0;
        int shortestDur = islands[0].t1Ms - islands[0].t0Ms;
        for (int i = 1; i < static_cast<int>(islands.size()); ++i) {
            const int dur = islands[static_cast<size_t>(i)].t1Ms - islands[static_cast<size_t>(i)].t0Ms;
            if (dur < shortestDur) {
                shortest = i;
                shortestDur = dur;
            }
        }
        islands.erase(islands.begin() + shortest);
    }
}

inline std::vector<int> allocateWordCounts(const std::vector<SpeechIsland>& islands, int wordCount) {
    const int k = static_cast<int>(islands.size());
    std::vector<int> counts(static_cast<size_t>(k), 0);
    if (k <= 0 || wordCount <= 0) return counts;
    if (wordCount <= k) {
        // One word in each of the first wordCount islands; leftover islands unused.
        for (int i = 0; i < wordCount; ++i) counts[static_cast<size_t>(i)] = 1;
        return counts;
    }
    std::vector<long long> durs(static_cast<size_t>(k), 1);
    long long total = 0;
    for (int i = 0; i < k; ++i) {
        durs[static_cast<size_t>(i)] = std::max(1, islands[static_cast<size_t>(i)].t1Ms - islands[static_cast<size_t>(i)].t0Ms);
        total += durs[static_cast<size_t>(i)];
    }
    // At least one word per island, remainder by largest remainder method.
    int remaining = wordCount - k;
    for (int i = 0; i < k; ++i) counts[static_cast<size_t>(i)] = 1;
    std::vector<std::pair<long long, int>> frac;
    frac.reserve(static_cast<size_t>(k));
    for (int i = 0; i < k; ++i) {
        const long long extra = (durs[static_cast<size_t>(i)] * remaining) / total;
        counts[static_cast<size_t>(i)] += static_cast<int>(extra);
        const long long rem = (durs[static_cast<size_t>(i)] * remaining) % total;
        frac.push_back({rem, i});
    }
    int assigned = 0;
    for (int i = 0; i < k; ++i) assigned += counts[static_cast<size_t>(i)] - 1;
    std::sort(frac.begin(), frac.end(), [](const auto& a, const auto& b) {
        if (a.first != b.first) return a.first > b.first;
        return a.second < b.second;
    });
    for (int i = 0; assigned < remaining && i < k; ++i) {
        counts[static_cast<size_t>(frac[static_cast<size_t>(i)].second)] += 1;
        assigned += 1;
    }
    return counts;
}

inline std::vector<AlignedWord> alignWordsToIslands(
    const std::vector<WordPrior>& priors,
    std::vector<SpeechIsland> islands) {
    std::vector<AlignedWord> words;
    words.reserve(priors.size());
    for (const auto& prior : priors) {
        AlignedWord word;
        word.text = prior.text;
        word.t0Ms = prior.rawT0Ms;
        word.t1Ms = std::max(prior.rawT0Ms, prior.rawT1Ms);
        word.rawT0Ms = prior.rawT0Ms;
        word.rawT1Ms = prior.rawT1Ms;
        word.fromIsland = false;
        words.push_back(word);
    }
    if (words.empty() || islands.empty()) return words;

    dropOrMergeIslands(islands, static_cast<int>(words.size()));
    if (islands.empty()) return words;

    if (static_cast<int>(islands.size()) == static_cast<int>(words.size())) {
        for (size_t i = 0; i < words.size(); ++i) {
            words[i].t0Ms = islands[i].t0Ms;
            words[i].t1Ms = islands[i].t1Ms;
            words[i].fromIsland = true;
        }
        return words;
    }

    const auto counts = allocateWordCounts(islands, static_cast<int>(words.size()));
    int cursor = 0;
    for (size_t i = 0; i < islands.size() && cursor < static_cast<int>(words.size()); ++i) {
        const int n = counts[i];
        if (n <= 0) continue;
        const int end = std::min(static_cast<int>(words.size()), cursor + n);
        applyIslandToWords(words, cursor, end, islands[i]);
        cursor = end;
    }
    return words;
}

inline std::vector<AlignedWord> alignWords(
    const std::vector<WordPrior>& priors,
    const float* pcm,
    int nSamples,
    int sampleRate = kAlignSampleRate) {
    return alignWordsToIslands(priors, detectSpeechIslands(pcm, nSamples, sampleRate));
}

}  // namespace studio_asr
