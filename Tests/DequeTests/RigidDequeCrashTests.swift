//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2025 - 2026 Apple Inc. and the Swift project authors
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
import DequeModule
#endif
import ContainersPreview

#if !os(Android) // Exit tests are not available on this platform
@Suite("RigidDeque Crash Tests")
struct RigidDequeCrashTests {

  // MARK: - Edge Cases and Error Conditions

  @Test("Append to full deque fails")
  func appendToFullDequeFails() async {
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque<Int>(capacity: 2)
      deque.append(1)
      deque.append(2)

      #expect(deque.isFull == true)
      deque.append(3) // Traps with "RigidDeque is full"
    }
  }

  @Test("Prepend to full deque fails")
  func prependToFullDequeFails() async {
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque<Int>(capacity: 2)
      deque.append(1)
      deque.append(2)

      #expect(deque.isFull == true)
      deque.prepend(0) // Traps with "RigidDeque is full"
    }
  }

  @Test("Invalid index access")
  func invalidIndexAccess() async {
    await #expect(processExitsWith: .failure) {
      let deque = RigidDeque(copying: [1, 2, 3])
      let _ = deque[-1]  // Index out of bounds
    }
    await #expect(processExitsWith: .failure) {
      let deque = RigidDeque(copying: [1, 2, 3])
      let _ = deque[3]  // Index out of bounds
    }
    #if false
    await #expect(processExitsWith: .failure) {
      let deque = RigidDeque(copying: [1, 2, 3])
      let _ = deque.borrowElement(at: 5) // Index out of bounds
    }
    #endif
  }

  @Test("Remove from empty deque")
  func removeFromEmptyDeque() async {
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque<Int>(capacity: 5)
      deque.removeFirst() // Can't remove first element of an empty RigidDeque
    }
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque<Int>(capacity: 5)
      deque.removeLast() // Can't remove last element of an empty RigidDeque
    }
  }

  @Test("nextMutableSpan with out-of-bounds index traps")
  func nextMutableSpanOutOfBoundsIndex() async {
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque(copying: [1, 2, 3])
      var index = -1
      _ = deque.nextMutableSpan(after: &index, maxCount: 1, limitedBy: deque.endIndex)
    }
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque(copying: [1, 2, 3])
      var index = 4  // valid range is 0...3 (count == 3)
      _ = deque.nextMutableSpan(after: &index, maxCount: 1, limitedBy: deque.endIndex)
    }
  }

  @Test("nextMutableSpan with non-positive maxCount traps")
  func nextMutableSpanNonPositiveMaximumCount() async {
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque(copying: [1, 2, 3])
      var index = 0
      _ = deque.nextMutableSpan(after: &index, maxCount: 0, limitedBy: deque.endIndex)
    }
    await #expect(processExitsWith: .failure) {
      var deque = RigidDeque(copying: [1, 2, 3])
      var index = 0
      _ = deque.nextMutableSpan(after: &index, maxCount: -1, limitedBy: deque.endIndex)
    }
  }

  @Test("Negative capacity or count traps")
  func negativeCapacity() async {
    await #expect(processExitsWith: .failure) {
      _ = RigidDeque<Int>(capacity: -1)
    }
    await #expect(processExitsWith: .failure) {
      _ = RigidDeque(repeating: 42, count: -1)
    }
    await #expect(processExitsWith: .failure) {
      _ = UniqueDeque(repeating: 42, count: -1)
    }
  }
}
#endif
