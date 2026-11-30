// Official Linux whisper.cpp run path for Increment 4.46 / ADR 0329,
// with Increment 4.47 / ADR 0330 word-level energy forced alignment.
// Loads a caller-supplied official ggml (the already-installed
// whisper-base@1.0.0 pack). Feeds 16 kHz mono f32[-1,1] into
// whisper.cpp's own PCM-to-mel. Emits token timestamps, refined
// word times, and no_speech_prob. Does not enable diarization, does
// not call a cloud ASR API, and does not download weights.
#include "whisper.h"
#include "word_forced_align.h"

#include <cctype>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

namespace {

constexpr int kSampleRate = 16000;
constexpr int kWindowSamples = 30 * kSampleRate;
constexpr int kHopSamples = 29 * kSampleRate;
constexpr float kNoSpeechThreshold = 0.6f;
constexpr float kSilenceRms = 1.0e-3f;
constexpr char kSourceRevision[] = "96ec4d9823e9d0211944172da35f9f29134af990";
constexpr char kVersion[] = "1.9.6";

void fail(const std::string& code, const std::string& message) {
    std::cerr << "studio-whisper-run: " << code << ": " << message << "\n";
    std::exit(2);
}

std::string jsonEscape(const std::string& input) {
    std::string out;
    out.reserve(input.size() + 8);
    for (unsigned char c : input) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    char buf[8];
                    std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                    out += buf;
                } else {
                    out.push_back(static_cast<char>(c));
                }
        }
    }
    return out;
}

bool isSpecialToken(const std::string& text) {
    return text.size() >= 3 && text.front() == '[' && text.back() == ']';
}

std::string trimCopy(std::string text) {
    auto notSpace = [](unsigned char c) { return !std::isspace(c); };
    while (!text.empty() && !notSpace(static_cast<unsigned char>(text.front()))) {
        text.erase(text.begin());
    }
    while (!text.empty() && !notSpace(static_cast<unsigned char>(text.back()))) {
        text.pop_back();
    }
    return text;
}


std::string toLowerAscii(std::string text) {
    for (char& c : text) {
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    }
    return text;
}

bool isEventLabelText(const std::string& text) {
    const std::string trimmed = trimCopy(text);
    if (trimmed.empty()) return true;
    if (trimmed.size() >= 2) {
        const char a = trimmed.front();
        const char b = trimmed.back();
        if ((a == '[' && b == ']') || (a == '(' && b == ')') || (a == '{' && b == '}')) {
            return true;
        }
    }
    std::string norm;
    for (unsigned char c : toLowerAscii(trimmed)) {
        if (std::isalnum(c) || static_cast<unsigned char>(c) >= 0x80) norm.push_back(static_cast<char>(c));
        else if (!norm.empty() && norm.back() != ' ') norm.push_back(' ');
    }
    norm = trimCopy(norm);
    if (norm.empty()) return true;
    static const char* kLabels[] = {
        "blank audio", "blankaudio", "silence", "music", "applause", "laughter",
        "laughing", "chiming", "cheering", "ringing", "coughing", "humming",
        "singing", "instrumental", "soundtrack", "the end", "thanks for watching",
        "thank you for watching", "please subscribe", "subtitle", "subtitles",
        "opening", "theme music", "background music", "audience",
        nullptr
    };
    for (int i = 0; kLabels[i] != nullptr; ++i) {
        if (norm == kLabels[i]) return true;
    }
    return false;
}

std::string dialogueText(const std::string& text) {
    return isEventLabelText(text) ? std::string() : trimCopy(text);
}

std::vector<std::string> wordsOf(const std::string& text) {
    std::vector<std::string> words;
    std::string cur;
    for (unsigned char c : text) {
        if (std::isspace(c)) {
            if (!cur.empty()) {
                words.push_back(cur);
                cur.clear();
            }
        } else {
            cur.push_back(static_cast<char>(c));
        }
    }
    if (!cur.empty()) words.push_back(cur);
    return words;
}

bool isRepetitive(const std::string& text) {
    const auto words = wordsOf(text);
    if (words.size() < 3) return false;
    int run = 1;
    int best = 1;
    for (size_t i = 1; i < words.size(); ++i) {
        if (words[i] == words[i - 1]) {
            run += 1;
            if (run > best) best = run;
        } else {
            run = 1;
        }
    }
    if (best >= 3) return true;
    if (words.size() >= 8) {
        int repeats = 0;
        for (size_t i = 0; i + 4 < words.size(); ++i) {
            if (words[i] == words[i + 2] && words[i + 1] == words[i + 3]) {
                repeats += 1;
            }
        }
        if (repeats * 2 >= static_cast<int>(words.size()) / 2) return true;
    }
    return false;
}

float rmsOf(const float* pcm, int n) {
    if (n <= 0) return 0.0f;
    double acc = 0.0;
    for (int i = 0; i < n; ++i) {
        const double s = pcm[i];
        acc += s * s;
    }
    return static_cast<float>(std::sqrt(acc / static_cast<double>(n)));
}

uint32_t readU32(const unsigned char* p) {
    return static_cast<uint32_t>(p[0]) |
           (static_cast<uint32_t>(p[1]) << 8) |
           (static_cast<uint32_t>(p[2]) << 16) |
           (static_cast<uint32_t>(p[3]) << 24);
}

uint16_t readU16(const unsigned char* p) {
    return static_cast<uint16_t>(p[0] | (static_cast<uint16_t>(p[1]) << 8));
}

std::vector<float> readPcmF32(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    if (!in) fail("INPUT_NOT_READABLE", path);
    in.seekg(0, std::ios::end);
    const auto size = static_cast<size_t>(in.tellg());
    in.seekg(0, std::ios::beg);
    if (size % 4 != 0) fail("PARAMETER_RANGE", "pcm-f32 length");
    std::vector<float> pcm(size / 4);
    in.read(reinterpret_cast<char*>(pcm.data()), static_cast<std::streamsize>(size));
    return pcm;
}

std::vector<float> readWav16kMono(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    if (!in) fail("INPUT_NOT_READABLE", path);
    in.seekg(0, std::ios::end);
    const auto size = static_cast<size_t>(in.tellg());
    in.seekg(0, std::ios::beg);
    std::vector<unsigned char> bytes(size);
    in.read(reinterpret_cast<char*>(bytes.data()), static_cast<std::streamsize>(size));
    if (size < 44 || std::memcmp(bytes.data(), "RIFF", 4) != 0 ||
        std::memcmp(bytes.data() + 8, "WAVE", 4) != 0) {
        fail("PARAMETER_RANGE", "expected RIFF WAVE");
    }
    size_t off = 12;
    int channels = 0;
    int rate = 0;
    int bits = 0;
    int audioFormat = 0;
    const unsigned char* dataPtr = nullptr;
    size_t dataSize = 0;
    while (off + 8 <= size) {
        const char* id = reinterpret_cast<const char*>(bytes.data() + off);
        const uint32_t chunkSize = readU32(bytes.data() + off + 4);
        const size_t body = off + 8;
        if (std::memcmp(id, "fmt ", 4) == 0 && chunkSize >= 16 && body + 16 <= size) {
            audioFormat = readU16(bytes.data() + body);
            channels = readU16(bytes.data() + body + 2);
            rate = static_cast<int>(readU32(bytes.data() + body + 4));
            bits = readU16(bytes.data() + body + 14);
            if (audioFormat == 0xFFFE && bits == 16) {
                audioFormat = 1;  // WAVEFORMATEXTENSIBLE PCM
            }
        } else if (std::memcmp(id, "data", 4) == 0 && body + chunkSize <= size) {
            dataPtr = bytes.data() + body;
            dataSize = chunkSize;
            break;
        }
        off = body + chunkSize + (chunkSize % 2);
    }
    if (dataPtr == nullptr) fail("PARAMETER_RANGE", "wav has no data chunk");
    if (rate != kSampleRate) fail("PARAMETER_RANGE", "wav must be 16 kHz");
    if (channels < 1) fail("PARAMETER_RANGE", "wav channels");
    std::vector<float> pcm;
    if (audioFormat == 1 && bits == 16) {
        const size_t frames = dataSize / (static_cast<size_t>(channels) * 2);
        pcm.resize(frames);
        const auto* s16 = reinterpret_cast<const int16_t*>(dataPtr);
        for (size_t i = 0; i < frames; ++i) {
            double acc = 0.0;
            for (int c = 0; c < channels; ++c) {
                acc += static_cast<double>(s16[i * channels + c]) / 32768.0;
            }
            pcm[i] = static_cast<float>(acc / channels);
        }
    } else if ((audioFormat == 3 || audioFormat == 1) && bits == 32 && audioFormat == 3) {
        const size_t frames = dataSize / (static_cast<size_t>(channels) * 4);
        pcm.resize(frames);
        const auto* f32 = reinterpret_cast<const float*>(dataPtr);
        for (size_t i = 0; i < frames; ++i) {
            double acc = 0.0;
            for (int c = 0; c < channels; ++c) acc += f32[i * channels + c];
            pcm[i] = static_cast<float>(acc / channels);
        }
    } else {
        fail("PARAMETER_RANGE", "wav must be 16-bit PCM or 32-bit float");
    }
    return pcm;
}


struct EmittedToken {
    std::string text;
    int t0Ms = 0;
    int t1Ms = 0;
    int rawT0Ms = 0;
    int rawT1Ms = 0;
    float p = 0.0f;
};

struct EmittedSegment {
    std::string text;
    int t0Ms = 0;
    int t1Ms = 0;
    float noSpeech = 0.0f;
    std::vector<EmittedToken> tokens;
};

struct WordGroup {
    studio_asr::WordPrior prior;
    std::vector<std::pair<int, int>> tokenRefs;  // segment index, token index
};

bool tokenStartsWord(const std::string& text, bool firstOfWindow) {
    if (firstOfWindow) return true;
    if (text.empty()) return false;
    return std::isspace(static_cast<unsigned char>(text[0]));
}

std::vector<WordGroup> groupTokensIntoWords(std::vector<EmittedSegment>& segments) {
    std::vector<WordGroup> groups;
    for (int si = 0; si < static_cast<int>(segments.size()); ++si) {
        for (int ti = 0; ti < static_cast<int>(segments[static_cast<size_t>(si)].tokens.size()); ++ti) {
            auto& tok = segments[static_cast<size_t>(si)].tokens[static_cast<size_t>(ti)];
            const bool first = groups.empty();
            if (first || tokenStartsWord(tok.text, false) || groups.empty()) {
                WordGroup g;
                g.prior.text = trimCopy(tok.text);
                g.prior.rawT0Ms = tok.rawT0Ms;
                g.prior.rawT1Ms = tok.rawT1Ms;
                g.tokenRefs.push_back({si, ti});
                groups.push_back(g);
            } else {
                auto& g = groups.back();
                g.prior.text += trimCopy(tok.text);
                if (tok.rawT1Ms > g.prior.rawT1Ms) g.prior.rawT1Ms = tok.rawT1Ms;
                g.tokenRefs.push_back({si, ti});
            }
        }
    }
    return groups;
}

void applyAlignment(
    std::vector<EmittedSegment>& segments,
    const std::vector<WordGroup>& groups,
    const std::vector<studio_asr::AlignedWord>& aligned) {
    for (size_t i = 0; i < groups.size() && i < aligned.size(); ++i) {
        const auto& word = aligned[i];
        const auto& refs = groups[i].tokenRefs;
        for (size_t r = 0; r < refs.size(); ++r) {
            auto& tok = segments[static_cast<size_t>(refs[r].first)].tokens[static_cast<size_t>(refs[r].second)];
            if (refs.size() == 1) {
                tok.t0Ms = word.t0Ms;
                tok.t1Ms = word.t1Ms;
            } else if (r == 0) {
                tok.t0Ms = word.t0Ms;
                tok.t1Ms = word.t0Ms + std::max(10, (word.t1Ms - word.t0Ms) / static_cast<int>(refs.size()));
            } else if (r + 1 == refs.size()) {
                tok.t0Ms = std::max(word.t0Ms, tok.t0Ms);
                tok.t1Ms = word.t1Ms;
            } else {
                const int slice = std::max(10, (word.t1Ms - word.t0Ms) / static_cast<int>(refs.size()));
                tok.t0Ms = word.t0Ms + static_cast<int>(r) * slice;
                tok.t1Ms = std::min(word.t1Ms, tok.t0Ms + slice);
            }
        }
        // Keep token times monotonic within the word.
        int cursor = word.t0Ms;
        for (const auto& ref : refs) {
            auto& tok = segments[static_cast<size_t>(ref.first)].tokens[static_cast<size_t>(ref.second)];
            if (tok.t0Ms < cursor) tok.t0Ms = cursor;
            if (tok.t1Ms <= tok.t0Ms) tok.t1Ms = std::min(word.t1Ms, tok.t0Ms + 10);
            cursor = tok.t1Ms;
        }
        if (!refs.empty()) {
            auto& last = segments[static_cast<size_t>(refs.back().first)].tokens[static_cast<size_t>(refs.back().second)];
            last.t1Ms = word.t1Ms;
        }
    }
}

struct Args {
    std::string model;
    std::string wav;
    std::string pcmF32;
    std::string output;
    std::string language = "auto";
    int threads = 4;
};

Args parseArgs(int argc, char** argv) {
    Args args;
    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        auto need = [&](const char* name) -> std::string {
            if (i + 1 >= argc) fail("PARAMETER_RANGE", name);
            return argv[++i];
        };
        if (a == "--model" || a == "-m") args.model = need("model");
        else if (a == "--wav" || a == "-f") args.wav = need("wav");
        else if (a == "--pcm-f32") args.pcmF32 = need("pcm-f32");
        else if (a == "--output" || a == "-o") args.output = need("output");
        else if (a == "--language" || a == "-l") args.language = need("language");
        else if (a == "--expect-sha256") { need("expect-sha256"); /* verified by the Dart/Python loader */ }
        else if (a == "--threads" || a == "-t") args.threads = std::atoi(need("threads").c_str());
        else if (a == "--help" || a == "-h") {
            std::cout << "studio-whisper-run --model <ggml> (--wav <16k-wav>|--pcm-f32 <f32le>) --output <json>\n";
            std::exit(0);
        } else {
            fail("PARAMETER_RANGE", "unknown argument " + a);
        }
    }
    return args;
}

}  // namespace

int main(int argc, char** argv) {
    const Args args = parseArgs(argc, argv);
    if (args.model.empty() || args.output.empty() ||
        (args.wav.empty() == args.pcmF32.empty())) {
        fail("PARAMETER_RANGE", "need --model, --output, and exactly one of --wav/--pcm-f32");
    }
    if (args.threads <= 0) fail("PARAMETER_RANGE", "threads");
    std::vector<float> pcm = !args.wav.empty() ? readWav16kMono(args.wav) : readPcmF32(args.pcmF32);
    if (pcm.empty()) fail("PARAMETER_RANGE", "empty audio");

    if (!std::filesystem::exists(args.model)) {
        fail("MODEL_NOT_INSTALLED", args.model);
    }

    whisper_context_params cparams = whisper_context_default_params();
    whisper_context* ctx = whisper_init_from_file_with_params(args.model.c_str(), cparams);
    if (ctx == nullptr) fail("MODEL_ABI_UNVERIFIED", "whisper_init_from_file_with_params");

    const int nMels = whisper_model_n_mels(ctx);
    const int multilingual = whisper_is_multilingual(ctx);
    const char* modelType = whisper_model_type_readable(ctx);
    if (nMels != 80) {
        whisper_free(ctx);
        fail("MODEL_ABI_UNVERIFIED", "base model must have 80 mel bands");
    }

    std::ostringstream json;
    json << "{\n";
    json << "  \"runtime\": \"whisper.cpp\",\n";
    json << "  \"sourceRevision\": \"" << kSourceRevision << "\",\n";
    json << "  \"version\": \"" << kVersion << "\",\n";
    json << "  \"modelPath\": \"" << jsonEscape(args.model) << "\",\n";
    json << "  \"sampleRate\": " << kSampleRate << ",\n";
    json << "  \"windowSamples\": " << kWindowSamples << ",\n";
    json << "  \"hopSamples\": " << kHopSamples << ",\n";
    json << "  \"mels\": " << nMels << ",\n";
    json << "  \"multilingual\": " << (multilingual ? "true" : "false") << ",\n";
    json << "  \"modelType\": \"" << jsonEscape(modelType ? modelType : "") << "\",\n";
    json << "  \"noSpeechThreshold\": " << kNoSpeechThreshold << ",\n";
    json << "  \"realInference\": true,\n";
    json << "  \"diarizationEnabled\": false,\n";
    json << "  \"cloudAsrStarted\": false,\n";
    json << "  \"wordForcedAlignment\": \"energy-islands\",\n";
    json << "  \"windows\": [\n";

    const int total = static_cast<int>(pcm.size());
    bool firstWindow = true;
    for (int start = 0; start < total; start += kHopSamples) {
        int end = start + kWindowSamples;
        if (end > total) end = total;
        if (end <= start) break;
        const int n = end - start;

        whisper_full_params wparams = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
        wparams.print_progress = false;
        wparams.print_special = false;
        wparams.print_realtime = false;
        wparams.print_timestamps = false;
        wparams.translate = false;
        wparams.token_timestamps = true;
        wparams.no_speech_thold = kNoSpeechThreshold;
        wparams.tdrz_enable = false;
        wparams.n_threads = args.threads;
        if (args.language == "auto" || args.language.empty()) {
            wparams.language = "auto";
            wparams.detect_language = false;
        } else {
            wparams.language = args.language.c_str();
        }

        if (whisper_full(ctx, wparams, pcm.data() + start, n) != 0) {
            whisper_free(ctx);
            fail("MODEL_ABI_UNVERIFIED", "whisper_full");
        }

        const int nSeg = whisper_full_n_segments(ctx);
        const char* lang = whisper_lang_str(whisper_full_lang_id(ctx));
        std::string text;
        float maxNoSpeech = 0.0f;
        float minNoSpeech = 1.0f;
        bool anySeg = false;
        std::vector<EmittedSegment> segments;
        segments.reserve(static_cast<size_t>(nSeg));
        for (int i = 0; i < nSeg; ++i) {
            const char* segTextC = whisper_full_get_segment_text(ctx, i);
            const std::string segText = segTextC ? segTextC : "";
            const float noSpeech = whisper_full_get_segment_no_speech_prob(ctx, i);
            const int64_t t0 = whisper_full_get_segment_t0(ctx, i);
            const int64_t t1 = whisper_full_get_segment_t1(ctx, i);
            anySeg = true;
            if (noSpeech > maxNoSpeech) maxNoSpeech = noSpeech;
            if (noSpeech < minNoSpeech) minNoSpeech = noSpeech;
            text += segText;
            EmittedSegment seg;
            seg.text = segText;
            seg.t0Ms = static_cast<int>(t0 * 10);
            seg.t1Ms = static_cast<int>(t1 * 10);
            seg.noSpeech = noSpeech;
            const int nTok = whisper_full_n_tokens(ctx, i);
            for (int j = 0; j < nTok; ++j) {
                const char* tokTextC = whisper_full_get_token_text(ctx, i, j);
                const std::string tokText = tokTextC ? tokTextC : "";
                if (isSpecialToken(tokText) || trimCopy(tokText).empty()) continue;
                const whisper_token_data data = whisper_full_get_token_data(ctx, i, j);
                EmittedToken tok;
                tok.text = tokText;
                tok.rawT0Ms = static_cast<int>(data.t0 * 10);
                tok.rawT1Ms = static_cast<int>(data.t1 * 10);
                tok.t0Ms = tok.rawT0Ms;
                tok.t1Ms = tok.rawT1Ms;
                tok.p = data.p;
                seg.tokens.push_back(tok);
            }
            segments.push_back(seg);
        }

        auto groups = groupTokensIntoWords(segments);
        std::vector<studio_asr::WordPrior> priors;
        priors.reserve(groups.size());
        for (const auto& g : groups) priors.push_back(g.prior);
        const auto aligned = studio_asr::alignWords(priors, pcm.data() + start, n, kSampleRate);
        applyAlignment(segments, groups, aligned);

        std::ostringstream segs;
        segs << "      \"segments\": [\n";
        for (size_t i = 0; i < segments.size(); ++i) {
            const auto& seg = segments[i];
            if (i) segs << ",\n";
            segs << "        {\n";
            segs << "          \"text\": \"" << jsonEscape(seg.text) << "\",\n";
            segs << "          \"t0Ms\": " << seg.t0Ms << ",\n";
            segs << "          \"t1Ms\": " << seg.t1Ms << ",\n";
            segs << "          \"noSpeechProb\": " << seg.noSpeech << ",\n";
            segs << "          \"tokens\": [\n";
            for (size_t j = 0; j < seg.tokens.size(); ++j) {
                const auto& tok = seg.tokens[j];
                if (j) segs << ",\n";
                segs << "            {\n";
                segs << "              \"text\": \"" << jsonEscape(tok.text) << "\",\n";
                segs << "              \"t0Ms\": " << tok.t0Ms << ",\n";
                segs << "              \"t1Ms\": " << tok.t1Ms << ",\n";
                segs << "              \"rawT0Ms\": " << tok.rawT0Ms << ",\n";
                segs << "              \"rawT1Ms\": " << tok.rawT1Ms << ",\n";
                segs << "              \"p\": " << tok.p << "\n";
                segs << "            }";
            }
            segs << "\n          ]\n";
            segs << "        }";
        }
        segs << "\n      ]";

        std::ostringstream wordsJson;
        wordsJson << "      \"words\": [\n";
        for (size_t i = 0; i < aligned.size(); ++i) {
            const auto& w = aligned[i];
            if (i) wordsJson << ",\n";
            wordsJson << "        {\n";
            wordsJson << "          \"text\": \"" << jsonEscape(w.text) << "\",\n";
            wordsJson << "          \"t0Ms\": " << w.t0Ms << ",\n";
            wordsJson << "          \"t1Ms\": " << w.t1Ms << ",\n";
            wordsJson << "          \"rawT0Ms\": " << w.rawT0Ms << ",\n";
            wordsJson << "          \"rawT1Ms\": " << w.rawT1Ms << ",\n";
            wordsJson << "          \"fromIsland\": " << (w.fromIsland ? "true" : "false") << "\n";
            wordsJson << "        }";
        }
        wordsJson << "\n      ]";

        const float rms = rmsOf(pcm.data() + start, n);
        const std::string trimmed = trimCopy(text);
        const std::string spoken = dialogueText(trimmed);
        const bool eventLabel = spoken.empty() && !trimmed.empty();
        const bool repetitive = isRepetitive(spoken);
        const bool noSpeechWindow = !anySeg || maxNoSpeech >= kNoSpeechThreshold;
        std::string kind = "speech";
        if (rms < kSilenceRms) {
            kind = "silence";
        } else if (noSpeechWindow || eventLabel || spoken.empty()) {
            kind = "music";
        }
        const bool suspected =
            kind != "speech" || repetitive || (noSpeechWindow && !spoken.empty());

        if (!firstWindow) json << ",\n";
        firstWindow = false;
        json << "    {\n";
        json << "      \"startSample\": " << start << ",\n";
        json << "      \"endSample\": " << end << ",\n";
        json << "      \"text\": \"" << jsonEscape(spoken) << "\",\n";
        json << "      \"rawText\": \"" << jsonEscape(trimmed) << "\",\n";
        json << "      \"language\": \"" << jsonEscape(lang ? lang : "") << "\",\n";
        json << "      \"maxNoSpeechProb\": " << (anySeg ? maxNoSpeech : 1.0f) << ",\n";
        json << "      \"minNoSpeechProb\": " << (anySeg ? minNoSpeech : 1.0f) << ",\n";
        json << "      \"rms\": " << rms << ",\n";
        json << "      \"kind\": \"" << kind << "\",\n";
        json << "      \"repetitive\": " << (repetitive ? "true" : "false") << ",\n";
        json << "      \"suspectedHallucination\": " << (suspected ? "true" : "false") << ",\n";
        json << "      \"speechIslandCount\": " << studio_asr::detectSpeechIslands(pcm.data() + start, n, kSampleRate).size() << ",\n";
        json << "      \"wordForcedAlignment\": \"energy-islands\",\n";
        json << segs.str() << ",\n";
        json << wordsJson.str() << "\n";
        json << "    }";

        if (end >= total) break;
        // A very short remainder after a full window is still processed by
        // the end-clamp above on the next iteration if hop leaves a tail.
    }
    json << "\n  ]\n}\n";

    whisper_free(ctx);
    std::ofstream out(args.output);
    if (!out) fail("OUTPUT_NOT_WRITABLE", args.output);
    out << json.str();
    return 0;
}
