/**
 * @file vosk_gd.cpp
 * @author Eirik "Tapawingo"
 *
 * @brief Implementation of the threaded Vosk node (see vosk_gd.h).
 */

#include "vosk_gd.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cmath>

/// Vosk's log level: warnings and errors only.
static const int VOSK_LOG_LEVEL = 0;

using namespace godot;

void Vosk::_bind_methods() {
    ClassDB::bind_method(D_METHOD("init_wordlist", "modelPath", "wordsList", "sampleRate"), &Vosk::init_wordlist);
    ClassDB::bind_method(D_METHOD("set_wordlist", "wordsList"), &Vosk::set_wordlist);
    ClassDB::bind_method(D_METHOD("start"), &Vosk::start);
    ClassDB::bind_method(D_METHOD("push", "frames", "gate"), &Vosk::push);
    ClassDB::bind_method(D_METHOD("partial"), &Vosk::partial);
    ClassDB::bind_method(D_METHOD("take_results"), &Vosk::take_results);
    ClassDB::bind_method(D_METHOD("finish"), &Vosk::finish);
    ClassDB::bind_method(D_METHOD("is_finished"), &Vosk::is_finished);
    ClassDB::bind_method(D_METHOD("wait"), &Vosk::wait);
}

Vosk::~Vosk() {
    stop_worker();
    if (recognizer) {
        vosk_recognizer_free(recognizer);
    }
    if (model) {
        vosk_model_free(model);
    }
}

void Vosk::stop_worker() {
    if (!worker.joinable()) {
        return;
    }
    {
        std::lock_guard<std::mutex> lock(state_mutex);
        quit = true;
    }
    state_changed.notify_all();
    worker.join();
    quit = false;
}

void Vosk::init_wordlist(String modelPath, String wordsList, double sampleRate) {
    stop_worker();
    vosk_set_log_level(VOSK_LOG_LEVEL);
    if (recognizer) { vosk_recognizer_free(recognizer); recognizer = nullptr; }
    if (model) { vosk_model_free(model); model = nullptr; }

    model = vosk_model_new(modelPath.utf8().get_data());
    if (!model) {
        UtilityFunctions::push_error("Vosk: failed to load model at " + modelPath);
        return;
    }
    recognizer = vosk_recognizer_new_grm(model, (float)sampleRate, wordsList.utf8().get_data());
    if (!recognizer) {
        UtilityFunctions::push_error("Vosk: failed to create the recogniser");
        vosk_model_free(model); model = nullptr;
        return;
    }
    worker = std::thread(&Vosk::run, this);
}

void Vosk::set_wordlist(String wordsList) {
    if (!recognizer) {
        UtilityFunctions::push_warning("Vosk.set_wordlist: call init_wordlist first.");
        return;
    }
    std::lock_guard<std::mutex> lock(recognizer_mutex);
    vosk_recognizer_set_grm(recognizer, wordsList.utf8().get_data());
}

void Vosk::start() {
    // Waits for a chunk being decoded; a chunk of the last transmission taken off the queue
    // but not yet decoded sees the new number and is skipped, so no old sound reaches Vosk.
    std::lock_guard<std::mutex> rec_lock(recognizer_mutex);
    {
        std::lock_guard<std::mutex> lock(state_mutex);
        generation++;
        queue.clear();
        finished = false;
        partial_text = String();
        finals = PackedStringArray();
    }
    if (recognizer) {
        vosk_recognizer_reset(recognizer);
    }
}

double Vosk::push(PackedVector2Array frames, double gate) {
    const int64_t n = frames.size();
    const Vector2 *in = frames.ptr();
    float peak = 0.0f;
    for (int64_t i = 0; i < n; i++) {
        peak = std::max(peak, std::max(std::fabs(in[i].x), std::fabs(in[i].y)));
    }
    if (!recognizer || n == 0) {
        return peak;
    }
    std::vector<short> mono(n, 0);
    if (peak >= gate) {
        for (int64_t i = 0; i < n; i++) {
            const float v = (in[i].x + in[i].y) * 0.5f * 32767.0f;
            mono[i] = (short)std::clamp(v, -32768.0f, 32767.0f);
        }
    }
    {
        std::lock_guard<std::mutex> lock(state_mutex);
        queue.push_back(Job{std::move(mono), generation, false});
    }
    state_changed.notify_all();
    return peak;
}

void Vosk::run() {
    for (;;) {
        Job job;
        {
            std::unique_lock<std::mutex> lock(state_mutex);
            state_changed.wait(lock, [this] { return quit || !queue.empty(); });
            if (quit) {
                return;
            }
            job = std::move(queue.front());
            queue.pop_front();
        }
        String settled;
        String guess;
        {
            std::lock_guard<std::mutex> lock(recognizer_mutex);
            if (job.generation != generation) {
                continue;  // its transmission was replaced while it waited
            }
            if (job.end) {
                settled = String::utf8(vosk_recognizer_final_result(recognizer));
            } else if (vosk_recognizer_accept_waveform_s(recognizer, job.sound.data(), (int)job.sound.size())) {
                settled = String::utf8(vosk_recognizer_result(recognizer));
            } else {
                guess = String::utf8(vosk_recognizer_partial_result(recognizer));
            }
        }
        {
            std::lock_guard<std::mutex> lock(state_mutex);
            if (job.generation == generation) {
                if (!settled.is_empty()) {
                    finals.push_back(settled);
                    partial_text = String();
                } else {
                    partial_text = guess;
                }
                finished = finished || job.end;
            }
        }
        state_changed.notify_all();
    }
}

String Vosk::partial() {
    std::lock_guard<std::mutex> lock(state_mutex);
    return partial_text;
}

PackedStringArray Vosk::take_results() {
    std::lock_guard<std::mutex> lock(state_mutex);
    PackedStringArray out = finals;
    finals = PackedStringArray();
    return out;
}

void Vosk::finish() {
    {
        std::lock_guard<std::mutex> lock(state_mutex);
        if (!recognizer) {
            finished = true;
            return;
        }
        queue.push_back(Job{{}, generation, true});
    }
    state_changed.notify_all();
}

bool Vosk::is_finished() {
    std::lock_guard<std::mutex> lock(state_mutex);
    return finished;
}

void Vosk::wait() {
    std::unique_lock<std::mutex> lock(state_mutex);
    state_changed.wait(lock, [this] { return finished || !recognizer; });
}
