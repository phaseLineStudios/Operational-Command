/**
 * @file vosk_gd.h
 * @author Eirik "Tapawingo"
 *
 * @brief Godot GDExtension binding for the Vosk speech recognition engine.
 *
 * The `godot::Vosk` node recognises speech on its own thread: the game pushes microphone
 * frames each frame (push), reads the words heard so far (partial, take_results) and ends the
 * transmission (finish, then is_finished). Nothing Vosk does runs on the game's thread except
 * loading the model. Each transmission has its own number: sound or results of an earlier one
 * never reach a later one.
 *
 * @see https://alphacephei.com/vosk/
 */

#ifndef VOSK_GD_H
#define VOSK_GD_H

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>

#include <atomic>
#include <condition_variable>
#include <deque>
#include <mutex>
#include <thread>
#include <vector>

#include "vosk_api.h"

namespace godot {

class Vosk : public Node {
    GDCLASS(Vosk, Node)

private:
    VoskModel *model = nullptr;
    VoskRecognizer *recognizer = nullptr;

    std::thread worker;
    /// One piece of queued work: sound of transmission @c generation, or its end.
    struct Job {
        std::vector<short> sound;
        uint64_t generation;
        bool end;
    };

    /// Guards queue, quit, finished, partial_text and finals.
    std::mutex state_mutex;
    /// Wakes the worker (work queued, quit) and wait (transmission finished).
    std::condition_variable state_changed;
    /// Held while the recogniser is in use: by the worker, start and set_wordlist.
    std::mutex recognizer_mutex;
    std::deque<Job> queue;
    /// The current transmission; bumped by start while holding recognizer_mutex.
    std::atomic<uint64_t> generation{0};
    bool finished = false;
    bool quit = false;
    String partial_text;
    PackedStringArray finals;

    void run();
    void stop_worker();

protected:
    static void _bind_methods();

public:
    Vosk() = default;
    ~Vosk();

    /**
     * @brief Load the model at @p modelPath and listen for the words in @p wordsList (a JSON
     * array) in sound at @p sampleRate Hz (Vosk resamples to the model's rate). Starts the
     * recognition thread.
     */
    void init_wordlist(String modelPath, String wordsList, double sampleRate);

    /// @brief Listen for the words in @p wordsList (a JSON array) from now on.
    void set_wordlist(String wordsList);

    /// @brief Begin a transmission: forget queued sound and what was heard (finish the
    /// previous one first, or its words are lost).
    void start();

    /**
     * @brief Queue stereo frames (-1..1) for recognition, both channels mixed (some
     * microphones record on one side only). Frames whose loudest sample is under @p gate are
     * queued as silence. Returns that loudest sample.
     */
    double push(PackedVector2Array frames, double gate);

    /// @brief The recogniser's current guess for the unsettled words (Vosk partial JSON).
    String partial();

    /// @brief Pieces the recogniser settled on since the last call (Vosk result JSON each).
    PackedStringArray take_results();

    /// @brief End the transmission without waiting: the last piece arrives in take_results
    /// once the queued sound is recognised (is_finished).
    void finish();

    /// @brief The transmission ended by finish is fully recognised.
    bool is_finished();

    /// @brief Wait until is_finished (when a new transmission starts right away).
    void wait();
};

} // namespace godot

#endif // VOSK_GD_H
