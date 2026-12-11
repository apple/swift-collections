//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2021 - 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

import CollectionsBenchmark
import DequeModule

@inline(never)
fileprivate func appendReserveCapacity(_ input: UnsafeBufferPointer<Int>) -> RigidDeque<Int> {
  var deque = RigidDeque<Int>(capacity: input.count)
  for i in input {
    deque.append(i)
  }
  return deque
}

@inline(never)
fileprivate func prependReserveCapacity(_ input: UnsafeBufferPointer<Int>) -> RigidDeque<Int> {
  var deque = RigidDeque<Int>(capacity: input.count)
  for i in input {
    deque.prepend(i)
  }
  return deque
}

extension Benchmark {
  public mutating func addRigidDequeBenchmarks() {
    self.addSimpleExcludingDestruction(
      title: "RigidDeque<Int> append, reserving capacity",
      input: [Int].self
    ) { input in
      var result: RigidDeque<Int>? = nil
      input.withUnsafeBufferPointer {
        result = appendReserveCapacity($0)
      }
      return result.take()!
    }

    self.addSimpleExcludingDestruction(
      title: "RigidDeque<Int> prepend, reserving capacity",
      input: [Int].self
    ) { input in
      var result: RigidDeque<Int>? = nil
      input.withUnsafeBufferPointer {
        result = prependReserveCapacity($0)
      }
      return result.take()!
    }

    self.addDestruction(
      title: "RigidDeque<Int> deinit",
      input: [Int].self
    ) { input in
      var d = RigidDeque<Int>(capacity: input.count)
      for i in input {
        d.append(i)
      }
      return d
    }

    self.addDestruction(
      title: "RigidDeque<String> deinit",
      input: [Int].self
    ) { input in
      var d = RigidDeque<String>(capacity: input.count)
      for i in input {
        d.append(String(i))
      }
      return d
    }
  }
}
