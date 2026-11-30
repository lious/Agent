// Increment 4.47 unit checks for energy-island word alignment.
// Does not load whisper weights and does not invent timings.
#include "word_forced_align.h"

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <vector>

using studio_asr::AlignedWord;
using studio_asr::SpeechIsland;
using studio_asr::WordPrior;
using studio_asr::alignWords;
using studio_asr::detectSpeechIslands;

static int failures = 0;

static void expect(bool ok, const char* msg) {
    if (!ok) {
        std::fprintf(stderr, "FAIL: %s\n", msg);
        failures += 1;
    }
}

static std::vector<float> bursts(int nWords, int speechMs, int gapMs, int sampleRate = 16000) {
    const int speech = speechMs * sampleRate / 1000;
    const int gap = gapMs * sampleRate / 1000;
    const int total = nWords * speech + (nWords > 0 ? (nWords - 1) * gap : 0);
    std::vector<float> pcm(static_cast<size_t>(total), 0.0f);
    int cursor = 0;
    for (int w = 0; w < nWords; ++w) {
        for (int i = 0; i < speech && cursor + i < total; ++i) {
            // 440 Hz tone, amplitude 0.3
            pcm[static_cast<size_t>(cursor + i)] =
                0.3f * static_cast<float>(std::sin(2.0 * 3.141592653589793 * 440.0 * i / sampleRate));
        }
        cursor += speech;
        if (w + 1 < nWords) cursor += gap;
    }
    return pcm;
}

int main() {
    // 16 isolated words with 400 ms gaps, matching the constructed-truth ladder shape.
    const int speechMs = 450;
    const int gapMs = 400;
    auto pcm = bursts(16, speechMs, gapMs);
    auto islands = detectSpeechIslands(pcm.data(), static_cast<int>(pcm.size()));
    expect(static_cast<int>(islands.size()) == 16, "16 isolated bursts should yield 16 islands");
    std::vector<WordPrior> priors;
    // Deliberately shift raw times ~1.2 s early, like the 4.46 token-timestamp bug.
    for (int i = 0; i < 16; ++i) {
        WordPrior p;
        p.text = "w" + std::to_string(i);
        p.rawT0Ms = std::max(0, i * (speechMs + gapMs) - 1200);
        p.rawT1Ms = p.rawT0Ms + 300;
        priors.push_back(p);
    }
    auto aligned = alignWords(priors, pcm.data(), static_cast<int>(pcm.size()));
    expect(aligned.size() == 16, "16 words aligned");
    int maxErr = 0;
    for (int i = 0; i < 16; ++i) {
        const int gold = i * (speechMs + gapMs);
        const int err = std::abs(aligned[static_cast<size_t>(i)].t0Ms - gold);
        if (err > maxErr) maxErr = err;
        expect(aligned[static_cast<size_t>(i)].fromIsland, "word should be island-aligned");
    }
    expect(maxErr <= 20, "isolated-burst start error should be within one 10 ms frame");
    if (maxErr > 20) {
        std::fprintf(stderr, "  maxErr=%d\n", maxErr);
    }

    // Silence keeps raw times (no fabricated onsets).
    std::vector<float> silence(16000, 0.0f);
    std::vector<WordPrior> one = {{"hello", 120, 400}};
    auto silent = alignWords(one, silence.data(), static_cast<int>(silence.size()));
    expect(silent.size() == 1, "silence preserves the one prior");
    expect(silent[0].t0Ms == 120 && silent[0].t1Ms == 400, "silence does not invent a new onset");
    expect(!silent[0].fromIsland, "silence has no islands");

    // Continuous speech: one island, several words. Times stay inside the island and in order.
    auto longTone = bursts(1, 2000, 0);
    // pad 200 ms of leading silence
    std::vector<float> continuous(3200, 0.0f);
    continuous.insert(continuous.end(), longTone.begin(), longTone.end());
    std::vector<WordPrior> phrase = {
        {"ask", 0, 200},
        {"not", 200, 400},
        {"what", 400, 700},
    };
    auto phraseAligned = alignWords(phrase, continuous.data(), static_cast<int>(continuous.size()));
    expect(phraseAligned.size() == 3, "three words in one island");
    expect(phraseAligned[0].fromIsland && phraseAligned[2].fromIsland, "phrase words marked from island");
    expect(phraseAligned[0].t0Ms >= 190 && phraseAligned[0].t0Ms <= 220, "first word snaps to island onset (~200 ms)");
    expect(phraseAligned[2].t1Ms >= 2100 && phraseAligned[2].t1Ms <= 2220, "last word ends at island end");
    expect(phraseAligned[0].t0Ms < phraseAligned[1].t0Ms && phraseAligned[1].t0Ms < phraseAligned[2].t0Ms,
           "phrase times stay in order");

    // More short islands than words, with a large gap: drop the short noise burst.
    // 80 ms click at t=0, real word at t=1000 ms (400 ms tone), click at t=2500 ms (80 ms).
    std::vector<float> noisy(16000 * 3, 0.0f);
    for (int i = 0; i < 80 * 16; ++i) noisy[static_cast<size_t>(i)] = 0.25f * ((i % 2) ? 1.0f : -1.0f);
    const int wordStart = 1000 * 16;
    for (int i = 0; i < 400 * 16; ++i) {
        noisy[static_cast<size_t>(wordStart + i)] =
            0.3f * static_cast<float>(std::sin(2.0 * 3.141592653589793 * 440.0 * i / 16000.0));
    }
    const int click2 = 2500 * 16;
    for (int i = 0; i < 80 * 16; ++i) noisy[static_cast<size_t>(click2 + i)] = 0.25f * ((i % 2) ? 1.0f : -1.0f);
    std::vector<WordPrior> single = {{"north", 0, 300}};
    auto oneWord = alignWords(single, noisy.data(), static_cast<int>(noisy.size()));
    expect(oneWord.size() == 1, "one recognized word");
    expect(oneWord[0].fromIsland, "surviving island used");
    const int clickErr = std::abs(oneWord[0].t0Ms - 1000);
    expect(clickErr <= 20, "short noise islands are dropped, word snaps to the speech burst");
    if (clickErr > 20) {
        std::fprintf(stderr, "  click-case t0=%d err=%d\n", oneWord[0].t0Ms, clickErr);
    }

    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("word_forced_align_test: ok\n");
    return 0;
}
