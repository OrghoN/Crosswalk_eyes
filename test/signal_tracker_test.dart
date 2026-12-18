import 'package:crosswalk_eyes/signal/signal_state.dart';
import 'package:crosswalk_eyes/signal/signal_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

const hand = Detection(FrameObservation.hand, confidence: 0.9, centerX: 0.5);
const walk = Detection(FrameObservation.walk, confidence: 0.9, centerX: 0.5);
const weakWalk = Detection(FrameObservation.walk, confidence: 0.2);
const none = Detection.none();
const conflict = Detection(FrameObservation.conflict, confidence: 0.9);

/// Feeds detections 200 ms apart (5 frames per second) and records states.
class Harness {
  Harness({this.gap = const Duration(milliseconds: 200)});

  /// Time between frames.
  final Duration gap;
  final tracker = SignalTracker();
  DateTime now = DateTime(2026, 1, 1, 12);

  SignalState feed(Detection d, [int times = 1]) {
    late SignalState state;
    for (var i = 0; i < times; i++) {
      now = now.add(gap);
      state = tracker.update(d, now);
    }
    return state;
  }

  /// Flashing hand: on for 500 ms, off for 500 ms.
  SignalState flash(int cycles) {
    late SignalState state;
    for (var c = 0; c < cycles; c++) {
      for (var i = 0; i < 5; i++) {
        state = feed(i < 3 ? hand : none);
      }
    }
    return state;
  }
}

void main() {
  test('starts searching and stays searching with nothing in view', () {
    final h = Harness();
    expect(h.tracker.state, SignalState.searching);
    expect(h.feed(none, 10), SignalState.searching);
  });

  test('steady hand becomes dont walk', () {
    final h = Harness();
    expect(h.feed(hand, 2), SignalState.dontWalk);
    expect(h.feed(hand, 10), SignalState.dontWalk);
  });

  test('walk needs several confident frames in a row', () {
    final h = Harness();
    expect(h.feed(walk, 3), SignalState.searching);
    expect(h.feed(walk), SignalState.walk);
  });

  test('low confidence walk frames never give walk', () {
    final h = Harness();
    expect(h.feed(weakWalk, 20), isNot(SignalState.walk));
  });

  test('a missed frame in the middle resets the walk count', () {
    final h = Harness();
    h.feed(walk, 3);
    h.feed(none);
    expect(h.feed(walk, 3), isNot(SignalState.walk));
    expect(h.feed(walk), SignalState.walk);
  });

  test('a single hand frame ends walk at once', () {
    final h = Harness();
    h.feed(walk, 5);
    expect(h.feed(hand), isNot(SignalState.walk));
  });

  test('a conflicting frame ends walk at once', () {
    final h = Harness();
    h.feed(walk, 5);
    expect(h.feed(conflict), SignalState.unknown);
  });

  test('walk survives one missed frame but then expires', () {
    final h = Harness();
    h.feed(walk, 5);
    expect(h.feed(none), SignalState.walk);
    expect(h.feed(none, 4), SignalState.unknown);
  });

  test('losing the signal gives unknown, not the old answer', () {
    final h = Harness();
    h.feed(hand, 5);
    expect(h.feed(none, 10), SignalState.unknown);
  });

  test('dont walk is held through a brief miss', () {
    final h = Harness();
    h.feed(hand, 5);
    expect(h.feed(none, 2), SignalState.dontWalk);
  });

  test('flashing hand is detected', () {
    final h = Harness();
    h.feed(walk, 10);
    expect(h.flash(3), SignalState.flashingDontWalk);
  });

  test('flashing is held during the dark half of each flash', () {
    final h = Harness();
    h.flash(3);
    expect(h.feed(none), SignalState.flashingDontWalk);
  });

  test('a full cycle: dont walk, walk, flashing, dont walk', () {
    final h = Harness();
    expect(h.feed(hand, 15), SignalState.dontWalk);
    expect(h.feed(walk, 15), SignalState.walk);
    expect(h.flash(4), SignalState.flashingDontWalk);
    // Steady hand again: once the flashes leave the history window.
    expect(h.feed(hand, 20), SignalState.dontWalk);
  });

  test('reset goes back to searching', () {
    final h = Harness();
    h.feed(walk, 5);
    h.tracker.reset();
    expect(h.tracker.state, SignalState.searching);
    expect(h.tracker.targetX, isNull);
  });

  test('remembers where the signal was seen', () {
    final h = Harness();
    h.feed(const Detection(FrameObservation.hand, confidence: 1, centerX: 0.1));
    expect(h.tracker.targetX, closeTo(0.1, 1e-9));
  });

  group('on a slow phone (1.2 s per frame)', () {
    Harness slow() => Harness(gap: const Duration(milliseconds: 1200));

    test('one missed frame does not drop walk', () {
      final h = slow();
      expect(h.feed(walk, 4), SignalState.walk);
      expect(h.feed(none), SignalState.walk);
    });

    test('two missed frames do drop walk', () {
      final h = slow();
      h.feed(walk, 4);
      h.feed(none);
      expect(h.feed(none), isNot(SignalState.walk));
    });

    test('a hand still ends walk at once', () {
      final h = slow();
      h.feed(walk, 4);
      expect(h.feed(hand), isNot(SignalState.walk));
    });

    test('a steady hand stays dont walk through one miss', () {
      final h = slow();
      expect(h.feed(hand, 3), SignalState.dontWalk);
      expect(h.feed(none), SignalState.dontWalk);
    });

    test('the frame gap is measured', () {
      final h = slow();
      h.feed(none, 4);
      expect(h.tracker.typicalFrameGap, const Duration(milliseconds: 1200));
    });
  });
}
