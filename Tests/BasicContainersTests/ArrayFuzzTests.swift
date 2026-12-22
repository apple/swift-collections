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
import BasicContainers
import SpanPreview
#endif

fileprivate typealias Item = LifetimeTracked<Int>

/// The operations that `RigidArray` and `UniqueArray` have in common.
@available(SwiftStdlib 5.0, *)
fileprivate protocol FuzzedArray: ~Copyable {
  static var isDynamic: Bool { get }
  init(consuming array: consuming UniqueArray<Item>)

  var count: Int { get }
  var capacity: Int { get }
  var span: Span<Item> { @_lifetime(borrow self) get }
  mutating func setItem(at index: Int, to item: Item)
  mutating func edit<E: Error, R: ~Copyable>(
    _ body: (inout OutputSpan<Item>) throws(E) -> R
  ) throws(E) -> R
  mutating func swapAt(_ i: Int, _ j: Int)
  mutating func setCapacity(_ newCapacity: Int)
  mutating func reserveCapacity(_ n: Int)
  func clone() -> Self
  func clone(capacity: Int) -> Self
  static func == (left: borrowing Self, right: borrowing Self) -> Bool
  func hash(into hasher: inout Hasher)

  mutating func append(_ item: consuming Item)
  mutating func insert(_ item: consuming Item, at index: Int) -> Int
  mutating func remove(at index: Int) -> Item
  mutating func popLast() -> Item?
  mutating func removeLast() -> Item
  mutating func removeLast(_ k: Int)
  mutating func removeAll()
  mutating func removeSubrange(_ bounds: Range<Int>) -> Int
  mutating func removeSubrange(_ bounds: some RangeExpression<Int>) -> Int

  mutating func append<E: Error>(
    addingCount: Int,
    initializingWith: (inout OutputSpan<Item>) throws(E) -> Void
  ) throws(E) -> Range<Int>
  mutating func insert<E: Error>(
    addingCount: Int, at index: Int,
    initializingWith: (inout OutputSpan<Item>) throws(E) -> Void
  ) throws(E) -> Range<Int>
  mutating func replaceSubrange<E: Error>(
    _ subrange: Range<Int>, addingCount: Int,
    initializingWith: (inout OutputSpan<Item>) throws(E) -> Void
  ) throws(E) -> Range<Int>

  mutating func append(
    moving items: UnsafeMutableBufferPointer<Item>
  ) -> Range<Int>
  mutating func insert(
    moving items: UnsafeMutableBufferPointer<Item>, at index: Int
  ) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, moving items: UnsafeMutableBufferPointer<Item>
  ) -> Range<Int>
  mutating func append(moving items: inout OutputSpan<Item>) -> Range<Int>
  mutating func insert(
    moving items: inout OutputSpan<Item>, at index: Int
  ) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, moving items: inout OutputSpan<Item>
  ) -> Range<Int>
  mutating func append(moving items: inout RigidArray<Item>) -> Range<Int>
  mutating func insert(
    moving items: inout RigidArray<Item>, at index: Int
  ) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, moving items: inout RigidArray<Item>
  ) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, consuming items: consuming RigidArray<Item>
  ) -> Range<Int>

  mutating func append(
    copying items: UnsafeMutableBufferPointer<Item>
  ) -> Range<Int>
  mutating func insert(
    copying items: UnsafeMutableBufferPointer<Item>, at index: Int
  ) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, copying items: UnsafeBufferPointer<Item>
  ) -> Range<Int>
  mutating func append(copying items: Span<Item>) -> Range<Int>
  mutating func insert(copying items: Span<Item>, at index: Int) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, copying items: Span<Item>
  ) -> Range<Int>
  mutating func append(copying items: some Sequence<Item>)
  mutating func insert(
    copying items: some Collection<Item>, at index: Int
  ) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, copying items: __owned some Collection<Item>
  ) -> Range<Int>

#if UnstableContainersPreview
  mutating func append(moving items: inout InputSpan<Item>) -> Range<Int>
  mutating func insert(
    moving items: inout InputSpan<Item>, at index: Int
  ) -> Range<Int>
  mutating func replaceSubrange(
    _ subrange: Range<Int>, moving items: inout InputSpan<Item>
  ) -> Range<Int>
  mutating func replaceSubrange<E: Error>(
    _ subrange: Range<Int>,
    consumingWith: (inout InputSpan<Item>) -> Void,
    addingCount: Int,
    initializingWith: (inout OutputSpan<Item>) throws(E) -> Void
  ) throws(E) -> Range<Int>
  mutating func consumeSubrange(
    _ subrange: Range<Int>, consumingWith: (inout InputSpan<Item>) -> Void
  ) -> Int
  mutating func consumeSubrange<R: RangeExpression<Int>>(
    _ subrange: R, consumingWith: (inout InputSpan<Item>) -> Void
  ) -> Int
  mutating func consumeAll(consumingWith: (inout InputSpan<Item>) -> Void)
  mutating func consumeLast(
    _ n: Int, consumingWith: (inout InputSpan<Item>) -> Void)
#endif
#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  mutating func append<S: Iterable & ~Copyable & ~Escapable>(
    copying items: borrowing S
  ) throws(S.Failure) where S.Element == Item
  @_lifetime(&self)
  mutating func consumeSubrange(
    _ subrange: Range<Int>
  ) -> RigidArray<Item>.SubrangeConsumer
#endif
}

@available(SwiftStdlib 5.0, *)
extension RigidArray: FuzzedArray where Element == Item {
  fileprivate static var isDynamic: Bool { false }
  fileprivate mutating func setItem(at index: Int, to item: Item) {
    self[index] = item
  }
}

@available(SwiftStdlib 5.0, *)
extension UniqueArray: FuzzedArray where Element == Item {
  fileprivate static var isDynamic: Bool { true }
  fileprivate init(consuming array: consuming UniqueArray<Item>) {
    self = array
  }
  fileprivate mutating func setItem(at index: Int, to item: Item) {
    self[index] = item
  }
}

fileprivate struct FuzzError: Error {}

/// Where new items go: at the end, at an index, or in place of a subrange.
fileprivate enum Placement: CaseIterable {
  case append
  case insert
  case replace
}

/// An `initializingWith` callback that may stop early or throw.
@available(SwiftStdlib 5.0, *)
fileprivate struct Initializer {
  let values: [Int]
  let limit: Int
  let shouldThrow: Bool
  let tracker: LifetimeTracker

  func callAsFunction(
    _ target: inout OutputSpan<Item>
  ) throws(FuzzError) {
    expectEqual(target.freeCapacity, values.count)
    for value in values.prefix(limit) {
      target.append(tracker.instance(for: value))
    }
    if shouldThrow { throw FuzzError() }
  }
}

@available(SwiftStdlib 5.0, *)
fileprivate struct ArrayFuzzer<A: FuzzedArray & ~Copyable>: ~Copyable {
  var rng: RepeatableRandomNumberGenerator
  let tracker: LifetimeTracker
  var array: A
  var model: [Int] = []
  var nextValue = 1000
  /// The array must not reallocate if it already has this much capacity.
  var neededCapacity = 0

  init(seed: Int, tracker: LifetimeTracker) {
    self.rng = RepeatableRandomNumberGenerator(seed: seed)
    self.tracker = tracker
    let capacity = Int.random(in: 0 ... 12, using: &rng)
    self.array = A(consuming: UniqueArray(minimumCapacity: capacity))
    expectEqual(array.capacity, capacity)
  }

  mutating func roll(_ n: Int) -> Int {
    Int.random(in: 0 ..< n, using: &rng)
  }

  mutating func subrange() -> Range<Int> {
    let a = roll(model.count + 1)
    let b = roll(model.count + 1)
    return min(a, b) ..< max(a, b)
  }

  mutating func values(_ n: Int) -> [Int] {
    defer { nextValue += n }
    return Array(nextValue ..< nextValue + n)
  }

  /// Picks a random placement, the subrange it replaces, and new values that
  /// fit there.
  mutating func target() -> (Placement, Range<Int>, [Int]) {
    let placement = Placement.allCases[roll(3)]
    let range: Range<Int>
    switch placement {
    case .append:
      range = model.count ..< model.count
    case .insert:
      let i = roll(model.count + 1)
      range = i ..< i
    case .replace:
      range = subrange()
    }
    let free = array.capacity - model.count + range.count
    let n = roll(A.isDynamic ? 7 : min(free + 1, 7))
    neededCapacity = model.count - range.count + n
    return (placement, range, values(n))
  }

  mutating func initializer(for values: [Int]) -> Initializer {
    Initializer(
      values: values,
      limit: roll(2) == 0 ? values.count : roll(values.count + 1),
      shouldThrow: !values.isEmpty && roll(3) == 0,
      tracker: tracker)
  }

  mutating func initialize() {
    let (placement, range, values) = target()
    let i = range.lowerBound
    let n = values.count
    let body = initializer(for: values)
    do throws(FuzzError) {
      let result: Range<Int>
      switch placement {
      case .append:
        result = try array.append(
          addingCount: n, initializingWith: body.callAsFunction)
      case .insert:
        result = try array.insert(
          addingCount: n, at: i, initializingWith: body.callAsFunction)
      case .replace:
        result = try array.replaceSubrange(
          range, addingCount: n, initializingWith: body.callAsFunction)
      }
      expectFalse(body.shouldThrow)
      expectEqual(result, i ..< i + body.limit)
    } catch {
      expectTrue(body.shouldThrow)
    }
    model.replaceSubrange(range, with: values.prefix(body.limit))
  }

  mutating func move() {
    let (placement, range, values) = target()
    let i = range.lowerBound
    var items = RigidArray<Item>(capacity: values.count + 2)
    for value in values { items.append(tracker.instance(for: value)) }
    var result = 0 ..< 0
    switch roll(5) {
    case 0:
      items.edit { span in
        unsafe span.withUnsafeMutableBufferPointer { buffer, count in
          let source = buffer.extracting(0 ..< count)
          count = 0
          switch placement {
          case .append:
            result = unsafe array.append(moving: source)
          case .insert:
            result = unsafe array.insert(moving: source, at: i)
          case .replace:
            result = unsafe array.replaceSubrange(range, moving: source)
          }
        }
      }
    case 1:
      items.edit { span in
        switch placement {
        case .append: result = array.append(moving: &span)
        case .insert: result = array.insert(moving: &span, at: i)
        case .replace: result = array.replaceSubrange(range, moving: &span)
        }
        expectTrue(span.isEmpty)
      }
    case 2:
      switch placement {
      case .append: result = array.append(moving: &items)
      case .insert: result = array.insert(moving: &items, at: i)
      case .replace: result = array.replaceSubrange(range, moving: &items)
      }
      expectEqual(items.capacity, values.count + 2)
#if UnstableContainersPreview
    case 3:
      // Move the rest of a partially consumed span.
      items.insert(tracker.instance(for: 0), at: 0)
      items.consumeAll { span in
        _ = span.removeFirst()
        switch placement {
        case .append: result = array.append(moving: &span)
        case .insert: result = array.insert(moving: &span, at: i)
        case .replace: result = array.replaceSubrange(range, moving: &span)
        }
        expectTrue(span.isEmpty)
      }
#endif
    default:
      result = array.replaceSubrange(range, consuming: items)
      items = RigidArray()
    }
    expectTrue(items.isEmpty)
    expectEqual(result, i ..< i + values.count)
    model.replaceSubrange(range, with: values)
  }

  mutating func copy() {
    let (placement, range, values) = target()
    let i = range.lowerBound
    let expected = i ..< i + values.count
    var items = tracker.instances(for: values)
    var result = expected
    switch roll(4) {
    case 0:
      items.withUnsafeMutableBufferPointer { source in
        switch placement {
        case .append:
          result = unsafe array.append(copying: source)
        case .insert:
          result = unsafe array.insert(copying: source, at: i)
        case .replace:
          result = unsafe array.replaceSubrange(
            range, copying: UnsafeBufferPointer(source))
        }
      }
    case 1:
      let source = RigidArray(copying: items)
      let span = source.span
      switch placement {
      case .append: result = array.append(copying: span)
      case .insert: result = array.insert(copying: span, at: i)
      case .replace: result = array.replaceSubrange(range, copying: span)
      }
    case 2:
      switch placement {
      case .append: array.append(copying: items)
      case .insert: result = array.insert(copying: items, at: i)
      case .replace: result = array.replaceSubrange(range, copying: items)
      }
    default:
      let source = MinimalCollection(items)
      switch placement {
      case .append:
        array.append(
          copying: MinimalSequence(elements: items, underestimatedCount: .half))
      case .insert: result = array.insert(copying: source, at: i)
      case .replace: result = array.replaceSubrange(range, copying: source)
      }
    }
    expectEqual(result, expected)
    model.replaceSubrange(range, with: values)
  }

#if compiler(>=6.4) && UnstableContainersPreview
  /// Appends the contents of an iterable that may throw at the end.
  @available(SwiftStdlib 6.4, *)
  mutating func iterate() {
    let n = roll(A.isDynamic ? 7 : min(array.capacity - model.count + 1, 7))
    let items = tracker.instances(for: values(n))
    let shouldThrow = roll(2) == 0
    neededCapacity = model.count + n
    let source = CustomIterable<Item, FuzzError>(
      underestimatedCount: roll(n + 1), chunkSize: 1 + roll(4)
    ) { offset throws(FuzzError) in
      if offset < n { return items[offset] }
      if shouldThrow { throw FuzzError() }
      return nil
    }
    do throws(FuzzError) {
      try array.append(copying: source)
      expectFalse(shouldThrow)
    } catch {
      expectTrue(shouldThrow)
    }
    model += items.map { $0.payload }
  }
#endif

#if UnstableContainersPreview
  mutating func consumeItems() {
    var (_, range, values) = target()
    let limit = roll(range.count + 1)
    var consumed: [Int] = []
    func consume(_ source: inout InputSpan<Item>) {
      while consumed.count < limit, let item = source.popFirst() {
        consumed.append(item.payload)
      }
    }
    var result = range.lowerBound
    switch roll(6) {
    case 0:
      let body = initializer(for: values)
      do throws(FuzzError) {
        let added = try array.replaceSubrange(
          range,
          consumingWith: { consume(&$0) },
          addingCount: values.count,
          initializingWith: body.callAsFunction)
        expectFalse(body.shouldThrow)
        expectEqual(added, range.lowerBound ..< range.lowerBound + body.limit)
      } catch {
        expectTrue(body.shouldThrow)
      }
      values = Array(values.prefix(body.limit))
    case 1:
      range = range.lowerBound ..< model.count
      result = array.consumeSubrange(range.lowerBound...) { consume(&$0) }
      values = []
    case 2:
      range = 0 ..< model.count
      array.consumeAll { consume(&$0) }
      (result, values) = (0, [])
    case 3:
      range = range.lowerBound ..< model.count
      array.consumeLast(range.count) { consume(&$0) }
      values = []
#if compiler(>=6.4)
    case 4:
      let n = 1 + roll(4)
      var drain = array.consumeSubrange(range)
      while consumed.count < limit {
        var source = drain.drainNext(maxCount: n)
        expectEqual(source.count, min(n, range.count - consumed.count))
        consume(&source)
      }
      result = drain.finalize()
      values = []
#endif
    default:
      result = array.consumeSubrange(range) { consume(&$0) }
      values = []
    }
    expectEqual(result, range.lowerBound)
    expectEqualElements(consumed, model[range].prefix(limit))
    model.replaceSubrange(range, with: values)
  }
#endif

  mutating func remove() {
    let range = subrange()
    switch roll(7) {
    case 0:
      guard !model.isEmpty else { return }
      let i = roll(model.count)
      expectEqual(array.remove(at: i).payload, model.remove(at: i))
    case 1:
      expectEqual(array.popLast()?.payload, model.popLast())
    case 2:
      guard !model.isEmpty else { return }
      expectEqual(array.removeLast().payload, model.removeLast())
    case 3:
      array.removeLast(range.count)
      model.removeLast(range.count)
    case 4:
      expectEqual(array.removeSubrange(range), range.lowerBound)
      model.removeSubrange(range)
    case 5:
      expectEqual(array.removeSubrange(range.lowerBound...), range.lowerBound)
      model.removeSubrange(range.lowerBound...)
    default:
      guard roll(4) == 0 else { return }
      array.removeAll()
      model.removeAll()
    }
  }

  mutating func update() {
    let value = values(1)[0]
    let item = tracker.instance(for: value)
    let i = roll(model.count + 1)
    if i == model.count || roll(4) == 0 {
      guard A.isDynamic || model.count < array.capacity else { return }
      neededCapacity = model.count + 1
      if roll(2) == 0 {
        array.append(item)
        model.append(value)
      } else {
        expectEqual(array.insert(item, at: i), i)
        model.insert(value, at: i)
      }
      return
    }
    switch roll(3) {
    case 0:
      let j = roll(model.count)
      array.swapAt(i, j)
      model.swapAt(i, j)
    case 1:
      array.setItem(at: i, to: item)
      model[i] = value
    default:
      array.edit { span in
        _ = span.removeLast()
        span.append(item)
      }
      model[model.count - 1] = value
    }
  }

  mutating func resize() {
    let n = roll(model.count + 6)
    let capacity = array.capacity
    neededCapacity = .max
    switch roll(4) {
    case 0:
      array.setCapacity(n)
      expectEqual(array.capacity, max(n, model.count))
    case 1:
      array.reserveCapacity(n)
      expectEqual(array.capacity, max(n, capacity))
    case 2:
      var copy = array.clone()
      expectEqual(copy.capacity, model.count)
      expectTrue(copy == array)
      guard !model.isEmpty else { break }
      if roll(2) == 0 {
        _ = copy.removeLast()
      } else {
        copy.setItem(at: roll(model.count), to: tracker.instance(for: 0))
      }
      expectFalse(copy == array)
    default:
      let copy = array.clone(capacity: max(n, model.count))
      expectEqual(copy.capacity, max(n, model.count))
      expectTrue(copy == array)
      var left = Hasher()
      var right = Hasher()
      array.hash(into: &left)
      copy.hash(into: &right)
      expectEqual(left.finalize(), right.finalize())
      array = copy
    }
  }

  mutating func step() {
    // Stop after the first failure that would cause later steps to trap.
    guard array.count == model.count else { return }
    let capacity = array.capacity
    neededCapacity = 0
    switch roll(12) {
    case 0, 1: initialize()
    case 2, 3: move()
    case 4, 5: copy()
    case 6:
#if compiler(>=6.4) && UnstableContainersPreview
      if #available(SwiftStdlib 6.4, *) { iterate() }
#endif
    case 7, 8:
#if UnstableContainersPreview
      consumeItems()
#endif
    case 9: remove()
    case 10: update()
    default: resize()
    }
    if neededCapacity <= capacity {
      expectEqual(array.capacity, capacity)
    }
    expectEqual(tracker.instances, model.count)
    expectIterableContents(
      array.span, equivalentTo: model, by: { $0.payload == $1 },
      printer: { "\($0.payload)" })
  }
}

class ArrayFuzzTests: CollectionTestCase {
  override func setUp() {
    super.setUp()
    print("Global seed: \(RepeatableRandomNumberGenerator.globalSeed)")
  }

  /// Runs random sequences of operations on an array and checks it against a
  /// standard `Array` after each step.
  @available(SwiftStdlib 5.0, *)
  fileprivate func fuzz<A: FuzzedArray & ~Copyable>(_ type: A.Type) {
    withEvery("seed", in: 0 ..< 200) { seed in
      withLifetimeTracking { tracker in
        var fuzzer = ArrayFuzzer<A>(seed: seed, tracker: tracker)
        withEvery("step", in: 0 ..< 100) { _ in
          fuzzer.step()
        }
      }
    }
  }

  @available(SwiftStdlib 5.0, *)
  func test_RigidArray_fuzz() {
    fuzz(RigidArray<Item>.self)
  }

  @available(SwiftStdlib 5.0, *)
  func test_UniqueArray_fuzz() {
    fuzz(UniqueArray<Item>.self)
  }
}
