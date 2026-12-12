//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

import XCTest
#if COLLECTIONS_SINGLE_MODULE
import Collections
#else
import _CollectionsTestSupport
import DequeModule
import SpanPreview
#endif

/// Drives the random choices of a fuzz run from a fixed seed.
fileprivate struct FuzzGenerator {
  var rng: RepeatableRandomNumberGenerator
  var nextValue = 1000

  init(seed: Int) {
    self.rng = RepeatableRandomNumberGenerator(seed: seed)
  }

  mutating func roll(_ n: Int) -> Int {
    Int.random(in: 0 ..< n, using: &rng)
  }

  mutating func range(in count: Int) -> Range<Int> {
    let a = roll(count + 1)
    let b = roll(count + 1)
    return min(a, b) ..< max(a, b)
  }

  mutating func values(_ n: Int) -> [Int] {
    defer { nextValue += n }
    return Array(nextValue ..< nextValue + n)
  }
}

fileprivate struct FuzzError: Error {}

/// How an `initializingWith` callback should behave.
fileprivate enum FillMode: CaseIterable {
  case full
  case partial
  case throwing
}

@available(SwiftStdlib 5.0, *)
fileprivate func contents(
  _ deque: borrowing UniqueDeque<LifetimeTracked<Int>>
) -> [Int] {
  var result: [Int] = []
  var i = deque.startIndex
  while i < deque.endIndex {
    result.append(deque[i].payload)
    deque.formIndex(after: &i)
  }
  return result
}

@available(SwiftStdlib 5.0, *)
fileprivate func contents(
  _ deque: borrowing RigidDeque<LifetimeTracked<Int>>
) -> [Int] {
  var result: [Int] = []
  var i = deque.startIndex
  while i < deque.endIndex {
    result.append(deque[i].payload)
    deque.formIndex(after: &i)
  }
  return result
}

/// Fills `target` with tracked instances of `values`, stopping early or
/// throwing according to `mode`. Returns the values actually inserted.
fileprivate func fill(
  _ target: inout OutputSpan<LifetimeTracked<Int>>,
  from values: [Int],
  at offset: inout Int,
  limit: Int,
  mode: FillMode,
  tracker: LifetimeTracker
) throws(FuzzError) {
  while !target.isFull, offset < limit {
    target.append(tracker.instance(for: values[offset]))
    offset += 1
  }
  if mode == .throwing, offset == limit {
    throw FuzzError()
  }
}

class DequeFuzzTests: CollectionTestCase {
  /// Runs random sequences of operations on a `UniqueDeque` and checks it
  /// against a standard `Array` after each step.
  @available(SwiftStdlib 5.0, *)
  func test_UniqueDeque_fuzz() {
    withEvery("seed", in: 0 ..< 200) { (seed: Int) in
      withLifetimeTracking { tracker in
        var gen = FuzzGenerator(seed: seed)
        let capacity = gen.roll(8)
        let startSlot = capacity == 0 ? 0 : gen.roll(capacity)
        let count = gen.roll(capacity + 1)
        let layout = DequeLayout(
          capacity: capacity, startSlot: startSlot, count: count)
        var deque = UniqueDeque(layout: layout) { tracker.instance(for: $0) }
        var model = Array(0 ..< count)

        withEvery("step", in: 0 ..< 150) { (step: Int) in
          switch gen.roll(18) {
          case 0:
            let v = gen.values(1)[0]
            deque.append(tracker.instance(for: v))
            model.append(v)
          case 1:
            let v = gen.values(1)[0]
            deque.prepend(tracker.instance(for: v))
            model.insert(v, at: 0)
          case 2:
            let v = gen.values(1)[0]
            let i = gen.roll(model.count + 1)
            expectEqual(deque.insert(tracker.instance(for: v), at: i), i)
            model.insert(v, at: i)
          case 3:
            guard !model.isEmpty else { break }
            let i = gen.roll(model.count)
            expectEqual(deque.remove(at: i).payload, model.remove(at: i))
          case 4:
            let r = gen.range(in: model.count)
            deque.removeSubrange(r)
            model.removeSubrange(r)
          case 5:
            let k = gen.roll(model.count + 1)
            if gen.roll(2) == 0 {
              deque.removeFirst(k)
              model.removeFirst(k)
            } else {
              deque.removeLast(k)
              model.removeLast(k)
            }
          case 6:
            expectEqual(deque.popFirst()?.payload, model.first)
            if !model.isEmpty { model.removeFirst() }
          case 7:
            expectEqual(deque.popLast()?.payload, model.last)
            if !model.isEmpty { model.removeLast() }
          case 8:
            // Append, prepend or insert through an initializer that may
            // stop early or throw.
            let n = gen.roll(6)
            let values = gen.values(n)
            let limit = gen.roll(n + 1)
            let mode = FillMode.allCases[gen.roll(3)]
            let actual = mode == .full ? n : limit
            var offset = 0
            let which = gen.roll(3)
            let at = which == 0 ? model.count : which == 1 ? 0 : gen.roll(model.count + 1)
            do throws(FuzzError) {
              let r: Range<Int>
              switch which {
              case 0:
                r = try deque.append(addingCount: n) { target throws(FuzzError) in
                  try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
                }
              case 1:
                r = try deque.prepend(addingCount: n) { target throws(FuzzError) in
                  try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
                }
              default:
                r = try deque.insert(addingCount: n, at: at) { target throws(FuzzError) in
                  try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
                }
              }
              expectFalse(mode == .throwing && n > 0, "Expected an error")
              expectEqual(r, at ..< at + actual)
            } catch {
              expectEqual(mode, .throwing)
            }
            if mode != .throwing || actual > 0 {
              expectEqual(offset, actual)
            }
            model.insert(contentsOf: values.prefix(offset), at: at)
          case 9:
            // Replace a subrange through an initializer that may stop early
            // or throw.
            let r = gen.range(in: model.count)
            let n = gen.roll(6)
            let values = gen.values(n)
            let limit = gen.roll(n + 1)
            let mode = FillMode.allCases[gen.roll(3)]
            let actual = mode == .full ? n : limit
            var offset = 0
            do throws(FuzzError) {
              let result = try deque.replaceSubrange(r, addingCount: n) { target throws(FuzzError) in
                try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
              }
              expectFalse(mode == .throwing && n > 0, "Expected an error")
              expectEqual(result, r.lowerBound ..< r.lowerBound + actual)
            } catch {
              expectEqual(mode, .throwing)
            }
            model.replaceSubrange(r, with: values.prefix(offset))
          case 10:
#if UnstableContainersPreview
            // Replace a subrange, consuming some of the removed items and
            // initializing some new ones.
            let r = gen.range(in: model.count)
            let n = gen.roll(6)
            let values = gen.values(n)
            let limit = gen.roll(n + 1)
            let consumeLimit = gen.roll(r.count + 1)
            var consumed: [Int] = []
            var offset = 0
            let result = deque.replaceSubrange(
              r,
              consumingWith: { source in
                while consumed.count < consumeLimit, let item = source.popFirst() {
                  consumed.append(item.payload)
                }
              },
              addingCount: n,
              initializingWith: { target in
                try! fill(&target, from: values, at: &offset, limit: limit, mode: .partial, tracker: tracker)
              })
            expectEqualElements(consumed, model[r].prefix(consumeLimit))
            expectEqual(result, r.lowerBound ..< r.lowerBound + limit)
            model.replaceSubrange(r, with: values.prefix(limit))
#endif
          case 11:
#if UnstableContainersPreview
            // Consume a subrange, leaving some items for the deque to discard.
            let r = gen.range(in: model.count)
            let consumeLimit = gen.roll(r.count + 1)
            var consumed: [Int] = []
            deque.consumeSubrange(r) { source in
              while consumed.count < consumeLimit, let item = source.popFirst() {
                consumed.append(item.payload)
              }
            }
            expectEqualElements(consumed, model[r].prefix(consumeLimit))
            model.removeSubrange(r)
#endif
          case 12:
            let values = gen.values(gen.roll(6))
            let items = values.map { tracker.instance(for: $0) }
            let i = gen.roll(model.count + 1)
            switch gen.roll(3) {
            case 0:
              expectEqual(deque.insert(copying: items, at: i), i ..< i + items.count)
              model.insert(contentsOf: values, at: i)
            case 1:
              expectEqual(deque.prepend(copying: items), 0 ..< items.count)
              model.insert(contentsOf: values, at: 0)
            default:
              deque.append(copying: items)
              model.append(contentsOf: values)
            }
          case 13:
            let r = gen.range(in: model.count)
            let values = gen.values(gen.roll(6))
            let items = values.map { tracker.instance(for: $0) }
            expectEqual(
              deque.replaceSubrange(r, copying: items),
              r.lowerBound ..< r.lowerBound + items.count)
            model.replaceSubrange(r, with: values)
          case 14:
            let newCapacity = model.count + gen.roll(6)
            deque.setCapacity(newCapacity)
            expectEqual(deque.capacity, newCapacity)
          case 15:
            deque.reserveCapacity(model.count + gen.roll(10))
          case 16:
            guard !model.isEmpty else { break }
            let i = gen.roll(model.count)
            let j = gen.roll(model.count)
            deque.swapAt(i, j)
            model.swapAt(i, j)
          default:
            if gen.roll(5) == 0 {
              deque.removeAll()
              model.removeAll()
            } else if !model.isEmpty {
              let i = gen.roll(model.count)
              let v = gen.values(1)[0]
              deque[i] = tracker.instance(for: v)
              model[i] = v
            }
          }
          expectEqual(deque.count, model.count)
          expectLessThanOrEqual(deque.count, deque.capacity)
          expectEqualElements(contents(deque), model)
        }
      }
    }
  }

  /// Runs random sequences of operations on a `RigidDeque` and checks it
  /// against a standard `Array` after each step. Operations that would
  /// exceed the fixed capacity are skipped.
  @available(SwiftStdlib 5.0, *)
  func test_RigidDeque_fuzz() {
    withEvery("seed", in: 0 ..< 200) { (seed: Int) in
      withLifetimeTracking { tracker in
        var gen = FuzzGenerator(seed: seed)
        let capacity = gen.roll(12)
        let startSlot = capacity == 0 ? 0 : gen.roll(capacity)
        let count = gen.roll(capacity + 1)
        let layout = DequeLayout(
          capacity: capacity, startSlot: startSlot, count: count)
        var deque = RigidDeque(layout: layout) { tracker.instance(for: $0) }
        var model = Array(0 ..< count)

        withEvery("step", in: 0 ..< 150) { (step: Int) in
          let free = deque.freeCapacity
          switch gen.roll(12) {
          case 0:
            guard free > 0 else { break }
            let v = gen.values(1)[0]
            if gen.roll(2) == 0 {
              deque.append(tracker.instance(for: v))
              model.append(v)
            } else {
              deque.prepend(tracker.instance(for: v))
              model.insert(v, at: 0)
            }
          case 1:
            guard free > 0 else { break }
            let v = gen.values(1)[0]
            let i = gen.roll(model.count + 1)
            expectEqual(deque.insert(tracker.instance(for: v), at: i), i)
            model.insert(v, at: i)
          case 2:
            guard !model.isEmpty else { break }
            let i = gen.roll(model.count)
            expectEqual(deque.remove(at: i).payload, model.remove(at: i))
          case 3:
            let r = gen.range(in: model.count)
            deque.removeSubrange(r)
            model.removeSubrange(r)
          case 4:
            let n = gen.roll(free + 1)
            let values = gen.values(n)
            let limit = gen.roll(n + 1)
            let mode = FillMode.allCases[gen.roll(3)]
            let actual = mode == .full ? n : limit
            var offset = 0
            let which = gen.roll(3)
            let at = which == 0 ? model.count : which == 1 ? 0 : gen.roll(model.count + 1)
            do throws(FuzzError) {
              let r: Range<Int>
              switch which {
              case 0:
                r = try deque.append(addingCount: n) { target throws(FuzzError) in
                  try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
                }
              case 1:
                r = try deque.prepend(addingCount: n) { target throws(FuzzError) in
                  try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
                }
              default:
                r = try deque.insert(addingCount: n, at: at) { target throws(FuzzError) in
                  try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
                }
              }
              expectFalse(mode == .throwing && n > 0, "Expected an error")
              expectEqual(r, at ..< at + actual)
            } catch {
              expectEqual(mode, .throwing)
            }
            model.insert(contentsOf: values.prefix(offset), at: at)
          case 5:
            let r = gen.range(in: model.count)
            let n = gen.roll(free + r.count + 1)
            let values = gen.values(n)
            let limit = gen.roll(n + 1)
            let mode = FillMode.allCases[gen.roll(3)]
            let actual = mode == .full ? n : limit
            var offset = 0
            do throws(FuzzError) {
              let result = try deque.replaceSubrange(r, addingCount: n) { target throws(FuzzError) in
                try fill(&target, from: values, at: &offset, limit: actual, mode: mode, tracker: tracker)
              }
              expectFalse(mode == .throwing && n > 0, "Expected an error")
              expectEqual(result, r.lowerBound ..< r.lowerBound + actual)
            } catch {
              expectEqual(mode, .throwing)
            }
            model.replaceSubrange(r, with: values.prefix(offset))
          case 6:
#if UnstableContainersPreview
            let r = gen.range(in: model.count)
            let n = gen.roll(free + r.count + 1)
            let values = gen.values(n)
            let limit = gen.roll(n + 1)
            let consumeLimit = gen.roll(r.count + 1)
            var consumed: [Int] = []
            var offset = 0
            let result = deque.replaceSubrange(
              r,
              consumingWith: { source in
                while consumed.count < consumeLimit, let item = source.popFirst() {
                  consumed.append(item.payload)
                }
              },
              addingCount: n,
              initializingWith: { target in
                try! fill(&target, from: values, at: &offset, limit: limit, mode: .partial, tracker: tracker)
              })
            expectEqualElements(consumed, model[r].prefix(consumeLimit))
            expectEqual(result, r.lowerBound ..< r.lowerBound + limit)
            model.replaceSubrange(r, with: values.prefix(limit))
#endif
          case 7:
#if UnstableContainersPreview
            let r = gen.range(in: model.count)
            let consumeLimit = gen.roll(r.count + 1)
            var consumed: [Int] = []
            deque.consumeSubrange(r) { source in
              while consumed.count < consumeLimit, let item = source.popFirst() {
                consumed.append(item.payload)
              }
            }
            expectEqualElements(consumed, model[r].prefix(consumeLimit))
            model.removeSubrange(r)
#endif
          case 8:
            let r = gen.range(in: model.count)
            let values = gen.values(gen.roll(free + r.count + 1))
            let items = values.map { tracker.instance(for: $0) }
            expectEqual(
              deque.replaceSubrange(r, copying: items),
              r.lowerBound ..< r.lowerBound + items.count)
            model.replaceSubrange(r, with: values)
          case 9:
            let values = gen.values(gen.roll(free + 1))
            let items = values.map { tracker.instance(for: $0) }
            let i = gen.roll(model.count + 1)
            expectEqual(deque.insert(copying: items, at: i), i ..< i + items.count)
            model.insert(contentsOf: values, at: i)
          case 10:
            let newCapacity = model.count + gen.roll(6)
            deque.setCapacity(newCapacity)
            expectEqual(deque.capacity, newCapacity)
          default:
            let k = gen.roll(model.count + 1)
            if gen.roll(2) == 0 {
              deque.removeFirst(k)
              model.removeFirst(k)
            } else {
              deque.removeLast(k)
              model.removeLast(k)
            }
          }
          expectEqual(deque.count, model.count)
          expectLessThanOrEqual(deque.count, deque.capacity)
          expectEqualElements(contents(deque), model)
        }
      }
    }
  }
}
