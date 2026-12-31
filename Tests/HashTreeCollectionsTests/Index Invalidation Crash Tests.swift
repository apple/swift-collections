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

import Testing
#if COLLECTIONS_SINGLE_MODULE
import Collections
#else
import HashTreeCollections
#endif

#if !os(Android) // Exit tests are not available on this platform
// In every test, the stale index addresses an item that is still in memory, so
// that a failure to invalidate it shows up as a successful exit, not a crash.
@Suite("TreeSet and TreeDictionary Index Invalidation Crash Tests")
struct IndexInvalidationCrashTests {
  @Test("TreeDictionary.updateValue(forKey:default:with:) invalidates indices")
  func updateValueForKeyDefault() async {
    await #expect(processExitsWith: .failure) {
      var d: TreeDictionary = [RawCollider(1): 1, RawCollider(2): 2]
      let i = d.startIndex
      d.updateValue(forKey: RawCollider(1), default: 0) { $0 += 1 }
      _ = d[i] // Traps with "Invalid index"
    }
  }

  @Test("TreeSet.update(with:) invalidates indices")
  func updateWith() async {
    await #expect(processExitsWith: .failure) {
      // 0x20, 0x40 and 0x60 share a child node.
      var s: TreeSet = [RawCollider(1), RawCollider(0x20), RawCollider(0x40)]
      let i = s.firstIndex(of: RawCollider(1))!
      s.update(with: RawCollider(0x60))
      _ = s[i] // Traps with "Invalid index"
    }
    await #expect(processExitsWith: .failure) {
      let copy: TreeSet = [RawCollider(1), RawCollider(0x20), RawCollider(0x40)]
      var s = copy
      s.insert(RawCollider(2))
      let i = s.firstIndex(of: RawCollider(0x20))!
      s.update(with: RawCollider(0x20)) // Replaces the node that `i` points to
      _ = s[i] // Traps with "Invalid index"
      _ = copy
    }
  }

  @Test("Set operations that change nothing don't revive invalid indices")
  func setOperations() async {
    await #expect(processExitsWith: .failure) {
      var s = TreeSet<RawCollider>()
        .union([RawCollider(1), RawCollider(0x20), RawCollider(0x40)])
      let i = s.firstIndex(of: RawCollider(1))!
      s.insert(RawCollider(0x60))
      s.formUnion([] as [RawCollider])
      _ = s[i] // Traps with "Invalid index"
    }
    await #expect(processExitsWith: .failure) {
      var s = TreeSet<RawCollider>()
        .union([RawCollider(1), RawCollider(0x20), RawCollider(0x40)])
      let i = s.firstIndex(of: RawCollider(1))!
      s.insert(RawCollider(0x60))
      s.subtract([] as [RawCollider])
      _ = s[i] // Traps with "Invalid index"
    }
    await #expect(processExitsWith: .failure) {
      var s = TreeSet<RawCollider>()
        .union([RawCollider(1), RawCollider(0x20), RawCollider(0x40)])
      let i = s.firstIndex(of: RawCollider(1))!
      s.insert(RawCollider(0x60))
      s.formSymmetricDifference([] as Set<RawCollider>)
      _ = s[i] // Traps with "Invalid index"
    }
    await #expect(processExitsWith: .failure) {
      var s = TreeSet<RawCollider>()
        .union(TreeSet([RawCollider(1), RawCollider(0x20), RawCollider(0x40)]))
      let i = s.firstIndex(of: RawCollider(1))!
      s.insert(RawCollider(0x60))
      s = TreeSet().union(s)
      _ = s[i] // Traps with "Invalid index"
    }
  }

  @Test("Indices don't carry over to a new tree at the same address")
  func reusedRootAddress() async {
    await #expect(processExitsWith: .failure) {
      var d: TreeDictionary = [
        RawCollider(1): 1, RawCollider(0x20): 2, RawCollider(0x40): 3,
      ]
      let i = d.index(forKey: RawCollider(1))!
      d = [:]
      d = [RawCollider(2): 1, RawCollider(0x21): 2, RawCollider(0x41): 3]
      _ = d[i] // Traps with "Invalid index"
    }
  }

  @Test("TreeSet indices don't carry over between copies that diverged")
  func divergingSets() async {
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0.insert(RawCollider(4)) }
    }
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0.remove(RawCollider(2)) }
    }
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0.update(with: RawCollider(2)) }
    }
  }

  @Test("TreeDictionary indices don't carry over between copies that diverged")
  func divergingDictionaries() async {
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0[RawCollider(2)] = 4 }
    }
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0[RawCollider(2), default: 0] = 4 }
    }
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0.updateValue(4, forKey: RawCollider(2)) }
    }
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0.removeValue(forKey: RawCollider(2)) }
    }
    await #expect(processExitsWith: .failure) {
      readStaleIndex { $0.merge([:] as TreeDictionary) { $1 } }
    }
  }
}

/// Apply `body` to two copies of a set, destroying the first before mutating
/// the second, so that the new root can reuse its address.
private func readStaleIndex(
  _ body: (inout TreeSet<RawCollider>) -> Void
) {
  let original: TreeSet = [RawCollider(1), RawCollider(2), RawCollider(3)]
  var a = original
  var b = original
  body(&a)
  let i = a.firstIndex(of: RawCollider(1))!
  a = []
  body(&b)
  _ = b[i] // Traps with "Invalid index"
  _ = original
}

private func readStaleIndex(
  _ body: (inout TreeDictionary<RawCollider, Int>) -> Void
) {
  let original: TreeDictionary = [
    RawCollider(1): 1, RawCollider(2): 2, RawCollider(3): 3,
  ]
  var a = original
  var b = original
  body(&a)
  let i = a.index(forKey: RawCollider(1))!
  a = [:]
  body(&b)
  _ = b[i] // Traps with "Invalid index"
  _ = original
}

@Suite("TreeSet and TreeDictionary End Index Crash Tests")
struct EndIndexCrashTests {
  @Test("TreeSet.remove(at:) traps on endIndex")
  func treeSetRemoveAtEndIndex() async {
    await #expect(processExitsWith: .failure) {
      var s: TreeSet = [1]
      s.remove(at: s.endIndex) // Traps with "Cannot remove item at end index"
    }
  }

  @Test("TreeDictionary.remove(at:) traps on endIndex")
  func treeDictionaryRemoveAtEndIndex() async {
    await #expect(processExitsWith: .failure) {
      var d: TreeDictionary = [1: 1]
      _ = d.remove(at: d.endIndex) // Traps with "Cannot remove item at end index"
    }
  }
}
#endif
