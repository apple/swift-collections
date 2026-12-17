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
import HashTreeCollections
#endif

fileprivate typealias Key = LifetimeTracked<RawCollider>
fileprivate typealias Value = LifetimeTracked<Int>
fileprivate typealias Dict = TreeDictionary<Key, Value>

/// The exact key instance (and value) we expect to find for each identity.
fileprivate typealias SetModel = [Int: Key]
fileprivate typealias DictModel = [Int: (key: Key, value: Int)]

fileprivate struct FuzzError: Error {}

fileprivate struct FuzzGenerator {
  var rng: RepeatableRandomNumberGenerator
  let tracker: LifetimeTracker
  var universe: [RawCollider] = []
  var nextValue = 1000

  /// Generates items whose hashes share a random number of leading digits with
  /// each other, up to and including all of them.
  init(seed: Int, tracker: LifetimeTracker) {
    self.rng = RepeatableRandomNumberGenerator(seed: seed)
    self.tracker = tracker
    for i in 0 ..< 16 {
      let new = UInt.random(in: .min ... .max, using: &rng)
      let old = i == 0 ? new : UInt(bitPattern: universe[roll(i)].hash.value)
      let mask = prefixMask()
      universe.append(RawCollider(i, Hash((old & mask) | (new & ~mask))))
    }
  }

  /// Covers a random number of leading hash digits; often all or just a few.
  mutating func prefixMask() -> UInt {
    let maxDepth = TreeSet<Int>._maxDepth
    let depth = [maxDepth, roll(3), roll(maxDepth)][roll(3)]
    return (1 as UInt) << UInt(depth * Hash.bucketBitWidth) &- 1
  }

  mutating func roll(_ n: Int) -> Int {
    Int.random(in: 0 ..< n, using: &rng)
  }

  /// A new instance of a random key.
  mutating func key() -> Key {
    tracker.instance(for: universe[roll(universe.count)])
  }

  mutating func value() -> Value {
    nextValue += 1
    return tracker.instance(for: nextValue)
  }

  /// New instances of a random subset of the keys that share a hash prefix,
  /// in random order.
  mutating func keys() -> [Key] {
    let mask = prefixMask()
    let prefix = universe[roll(universe.count)].hash.value
    let density = roll(9)
    return universe
      .filter { UInt(bitPattern: $0.hash.value ^ prefix) & mask == 0 }
      .filter { _ in roll(8) < density }
      .shuffled(using: &rng)
      .map { tracker.instance(for: $0) }
  }
}

fileprivate func model(_ keys: some Sequence<Key>) -> SetModel {
  SetModel(uniqueKeysWithValues: keys.map { ($0.payload.identity, $0) })
}

fileprivate func expectMatch(_ tree: TreeSet<Key>, _ model: SetModel) {
  expectEqual(tree.count, model.count)
  var rest = model
  for key in tree {
    expectTrue(rest.removeValue(forKey: key.payload.identity) === key, "\(key)")
  }
  expectTrue(rest.isEmpty, "Missing: \(rest)")
  tree._invariantCheck()
}

/// Trees with the same members must have the same shape, however they were
/// made. (`==` compares trees node by node.)
fileprivate func expectCanonical(_ tree: TreeSet<Key>) {
  expectEqual(tree, TreeSet(Array(tree)))
}

fileprivate func model(_ items: some Sequence<(Key, Value)>) -> DictModel {
  DictModel(uniqueKeysWithValues: items.map {
    ($0.payload.identity, ($0, $1.payload))
  })
}

fileprivate func expectMatch(_ tree: Dict, _ model: DictModel) {
  expectEqual(tree.count, model.count)
  var rest = model
  for (key, value) in tree {
    let expected = rest.removeValue(forKey: key.payload.identity)
    expectTrue(expected?.key === key, "\(key)")
    expectEqual(value.payload, expected?.value)
  }
  expectTrue(rest.isEmpty, "Missing: \(rest)")
  tree._invariantCheck()
}

class HashTreeFuzzTests: CollectionTestCase {
  override func setUp() {
    super.setUp()
    print("Global seed: \(RepeatableRandomNumberGenerator.globalSeed)")
  }

  /// Runs random operations on a few `TreeSet` values that share storage with
  /// each other, checking every one of them against its model after each step.
  func test_TreeSet_fuzz() {
    withEvery("seed", in: 0 ..< 150) { seed in
      withLifetimeTracking { tracker in
        var gen = FuzzGenerator(seed: seed, tracker: tracker)
        var trees = Array(repeating: TreeSet<Key>(), count: 3)
        var models = Array(repeating: SetModel(), count: 3)

        withEvery("step", in: 0 ..< 100) { step in
          let t = gen.roll(3)
          let m = models[t]
          let copy = gen.roll(2) == 0 ? trees[t] : nil
          switch gen.roll(12) {
          case 0:
            let u = gen.roll(3)
            trees[u] = trees[t]
            models[u] = m
          case 1:
            let keys = gen.keys()
            trees[t] = TreeSet(keys)
            models[t] = model(keys)
          case 2:
            let key = gen.key()
            let old = m[key.payload.identity]
            let r = trees[t].insert(key)
            expectEqual(r.inserted, old == nil)
            expectTrue(r.memberAfterInsert === old ?? key)
            models[t][key.payload.identity] = old ?? key
          case 3:
            let key = gen.key()
            expectTrue(trees[t].update(with: key) === m[key.payload.identity])
            models[t][key.payload.identity] = key
          case 4:
            let key = gen.key()
            let old = models[t].removeValue(forKey: key.payload.identity)
            expectTrue(trees[t].remove(key) === old)
          case 5:
            // Remove or replace the item at an index.
            let item = trees[t].randomElement(using: &gen.rng)?.payload
            let key = item.map { tracker.instance(for: $0) } ?? gen.key()
            let index = trees[t].firstIndex(of: key)
            expectEqual(index != nil, m[key.payload.identity] != nil)
            guard let index else { break }
            expectTrue(trees[t][index] === m[key.payload.identity])
            if gen.roll(2) == 0 {
              expectTrue(trees[t].remove(at: index) === m[key.payload.identity])
              models[t][key.payload.identity] = nil
            } else {
              let old = trees[t].update(key, at: index)
              expectTrue(old === m[key.payload.identity])
              models[t][key.payload.identity] = key
            }
          case 6:
            let removed = model(gen.keys())
            if gen.roll(2) == 0 {
              trees[t].removeAll { removed[$0.payload.identity] != nil }
            } else {
              trees[t] = trees[t].filter { removed[$0.payload.identity] == nil }
            }
            models[t] = m.filter { removed[$0.key] == nil }
          default:
            // Pick a second operand: another tree, a new one, or a variant of
            // this one.
            let u = gen.roll(3)
            var tree = trees[u]
            var n = models[u]
            switch gen.roll(3) {
            case 0:
              break
            case 1:
              let keys = gen.keys()
              tree = TreeSet(keys)
              n = model(keys)
            default:
              (tree, n) = (trees[t], m)
              for _ in 0 ..< gen.roll(3) {
                let key = gen.key()
                if n.removeValue(forKey: key.payload.identity) == nil {
                  n[key.payload.identity] = key
                  tree.insert(key)
                } else {
                  tree.remove(key)
                }
              }
            }
            let both = m.filter { n[$0.key] != nil }
            let left = m.filter { n[$0.key] == nil }
            let right = n.filter { m[$0.key] == nil }

            func check(_ result: TreeSet<Key>, _ expected: SetModel) {
              expectMatch(result, expected)
              expectCanonical(result)
              if gen.roll(4) == 0 {
                trees[t] = result
                models[t] = expected
              }
            }
            let a = trees[t]
            func checkAll(_ b: some Sequence<Key>) {
              expectEqual(a.isSubset(of: b), left.isEmpty)
              expectEqual(a.isSuperset(of: b), right.isEmpty)
              expectEqual(
                a.isStrictSubset(of: b), left.isEmpty && !right.isEmpty)
              expectEqual(
                a.isStrictSuperset(of: b), right.isEmpty && !left.isEmpty)
              expectEqual(a.isDisjoint(with: b), both.isEmpty)
              expectEqual(a.isEqualSet(to: b), left.isEmpty && right.isEmpty)
              check(a.union(b), m.merging(n) { a, _ in a })
              check(a.intersection(b), both)
              check(a.subtracting(b), left)
              check(a.symmetricDifference(b), left.merging(right) { a, _ in a })
            }
            switch gen.roll(4) {
            case 0:
              expectEqual(a == tree, left.isEmpty && right.isEmpty)
              checkAll(tree) // Forwards to the TreeSet overloads
            case 1:
              // `checkAll` wouldn't call the overloads that take a `Keys` view.
              let b = Dict(keys: tree) { _ in gen.value() }.keys
              expectEqual(a.isEqualSet(to: b), left.isEmpty && right.isEmpty)
              expectEqual(a.isSubset(of: b), left.isEmpty)
              expectEqual(a.isSuperset(of: b), right.isEmpty)
              expectEqual(
                a.isStrictSubset(of: b), left.isEmpty && !right.isEmpty)
              expectEqual(
                a.isStrictSuperset(of: b), right.isEmpty && !left.isEmpty)
              expectEqual(a.isDisjoint(with: b), both.isEmpty)
              check(a.union(b), m.merging(n) { a, _ in a })
              check(a.intersection(b), both)
              check(a.subtracting(b), left)
              check(a.symmetricDifference(b), left.merging(right) { a, _ in a })
            case 2:
              checkAll(Set(tree))
            default:
              // Later duplicates should be ignored.
              let copies = tree.filter { _ in gen.roll(3) == 0 }
                .map { tracker.instance(for: $0.payload) }
              checkAll(Array(tree) + copies)
            }
          }
          for i in 0 ..< 3 {
            expectMatch(trees[i], models[i])
          }
          if let copy { expectMatch(copy, m) }
          expectCanonical(trees[t])
        }
      }
    }
  }

  /// Runs random operations on a few `TreeDictionary` values that share storage
  /// with each other, checking every one of them after each step.
  func test_TreeDictionary_fuzz() {
    withEvery("seed", in: 0 ..< 150) { seed in
      withLifetimeTracking { tracker in
        var gen = FuzzGenerator(seed: seed, tracker: tracker)
        var trees = Array(repeating: Dict(), count: 3)
        var models = Array(repeating: DictModel(), count: 3)

        withEvery("step", in: 0 ..< 100) { step in
          let t = gen.roll(3)
          let u = gen.roll(3)
          let m = models[t]
          let n = models[u]
          let key = gen.key()
          let id = key.payload.identity
          let old = m[id]
          let copy = gen.roll(2) == 0 ? trees[t] : nil
          switch gen.roll(16) {
          case 0, 1:
            trees[u] = trees[t]
            models[u] = m
          case 2:
            let items = gen.keys().map { ($0, gen.value()) }
            let dict = Dictionary(uniqueKeysWithValues: items)
            switch gen.roll(3) {
            case 0: trees[t] = Dict(uniqueKeysWithValues: items)
            case 1: trees[t] = Dict(uniqueKeysWithValues: dict)
            default: trees[t] = Dict(dict, uniquingKeysWith: { $1 })
            }
            models[t] = model(items)
            let keys = items.map { $0.0 }
            expectEqualDictionaries(
              TreeDictionary(grouping: keys, by: { $0.payload.hash.value }),
              Dictionary(grouping: keys, by: { $0.payload.hash.value }))
          case 3:
            let value = gen.value()
            let r = trees[t].updateValue(value, forKey: key)
            expectEqual(r?.payload, old?.value)
            models[t][id] = (old?.key ?? key, value.payload)
          case 4:
            let value = gen.roll(2) == 0 ? gen.value() : nil
            trees[t][key] = value
            models[t][id] = value.map { (old?.key ?? key, $0.payload) }
          case 5:
            // Insert, replace, remove or keep, possibly throwing at the end.
            let value = gen.roll(2) == 0 ? gen.value() : nil
            let keep = gen.roll(4) == 0
            let shouldThrow = gen.roll(4) == 0
            _ = try? trees[t].updateValue(forKey: key) { v in
              expectEqual(v?.payload, old?.value)
              if !keep { v = value }
              if shouldThrow { throw FuzzError() }
            }
            if !keep {
              models[t][id] = value.map { (old?.key ?? key, $0.payload) }
            }
          case 6:
            let value = gen.value()
            let initial = gen.value()
            if gen.roll(2) == 0 {
              mutate(&trees[t][key, default: initial]) { v in
                expectEqual(v.payload, old?.value ?? initial.payload)
                v = value
              }
            } else {
              trees[t].updateValue(forKey: key, default: initial) { v in
                expectEqual(v.payload, old?.value ?? initial.payload)
                v = value
              }
            }
            models[t][id] = (old?.key ?? key, value.payload)
          case 7:
            let r = trees[t].removeValue(forKey: key)
            expectEqual(r?.payload, old?.value)
            models[t][id] = nil
          case 8:
            let index = trees[t].index(forKey: key)
            expectEqual(index != nil, old != nil)
            guard let index else { break }
            do {
              let d = trees[t]
              let offset = d.distance(from: d.startIndex, to: index)
              expectTrue(Array(d)[offset].key === old?.key)
              expectEqual(d.index(d.startIndex, offsetBy: offset), index)
            }
            let r = trees[t].remove(at: index)
            expectTrue(r.key === old?.key)
            expectEqual(r.value.payload, old?.value)
            models[t][id] = nil
          case 9, 10:
            if gen.roll(2) == 0 {
              let items = gen.keys().map { ($0, gen.value()) }
              trees[u] = Dict(uniqueKeysWithValues: items)
              models[u] = model(items)
            }
            let m = models[t]
            let n = models[u]
            let items = trees[u].map { ($0.key, $0.value) }
            let dict = Dictionary(uniqueKeysWithValues: items)
            let sub = { (a: Value, b: Value) in
              tracker.instance(for: a.payload &- b.payload)
            }
            switch gen.roll(7) {
            case 0: trees[t].merge(trees[u], uniquingKeysWith: sub)
            case 1: trees[t] = trees[t].merging(trees[u], uniquingKeysWith: sub)
            case 2: trees[t].merge(items, uniquingKeysWith: sub)
            case 3: trees[t] = trees[t].merging(items, uniquingKeysWith: sub)
            case 4: trees[t].merge(dict, uniquingKeysWith: sub)
            case 5: trees[t] = trees[t].merging(dict, uniquingKeysWith: sub)
            default:
              let all = trees[t].map { ($0.key, $0.value) } + items
              trees[t] = Dict(all, uniquingKeysWith: sub)
            }
            models[t] = m.merging(n) { ($0.key, $0.value &- $1.value) }
          case 11:
            // A merge that may fail can stop anywhere, but it must leave a
            // valid dictionary with all of the original keys.
            var calls = gen.roll(4)
            do {
              try trees[t].merge(trees[u]) { a, b in
                if calls == 0 { throw FuzzError() }
                calls -= 1
                return b
              }
              models[t] = m.merging(n) { ($0.key, $1.value) }
            } catch {
              models[t] = DictModel(
                trees[t].map { ($0.payload.identity, ($0, $1.payload)) },
                uniquingKeysWith: { a, _ in a })
              for (i, item) in models[t] {
                expectTrue(item.key === (m[i] ?? n[i])?.key)
                expectTrue([m[i]?.value, n[i]?.value].contains(item.value))
              }
              expectTrue(m.keys.allSatisfy { models[t][$0] != nil })
            }
          case 12:
            let removed = model(gen.keys())
            if gen.roll(2) == 0 {
              trees[t].removeAll { removed[$0.key.payload.identity] != nil }
            } else {
              trees[t] = trees[t].filter {
                removed[$0.key.payload.identity] == nil
              }
            }
            models[t] = m.filter { removed[$0.key] == nil }
          case 13:
            if gen.roll(2) == 0 {
              trees[t] = trees[t].mapValues {
                tracker.instance(for: $0.payload &+ 1)
              }
              models[t] = m.mapValues { ($0.key, $0.value &+ 1) }
            } else {
              trees[t] = trees[t].compactMapValues {
                $0.payload % 4 == 0 ? nil : $0
              }
              models[t] = m.filter { $0.value.value % 4 != 0 }
            }
          default:
            let a = trees[t].keys
            let b = trees[u].keys
            let c = TreeSet(b)
            let both = m.filter { n[$0.key] != nil }.mapValues { $0.key }
            let left = m.filter { n[$0.key] == nil }.mapValues { $0.key }
            expectEqual(a == b, m.keys == n.keys)
            expectMatch(TreeSet(a.intersection(b)), both)
            expectMatch(TreeSet(a.intersection(c)), both)
            expectMatch(TreeSet(a.subtracting(b)), left)
            expectMatch(TreeSet(a.subtracting(c)), left)
            expectEqual(
              trees[t] == trees[u],
              m.mapValues { $0.value } == n.mapValues { $0.value })
          }
          expectEqual(trees[t][key]?.payload, models[t][id]?.value)
          for i in 0 ..< 3 {
            expectMatch(trees[i], models[i])
          }
          if let copy { expectMatch(copy, m) }
          expectCanonical(TreeSet(trees[t].keys))
        }
      }
    }
  }
}
