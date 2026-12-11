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
@_optimize(none)
fileprivate func blackHole(_ value: Int) {}

@inline(never)
fileprivate func append(_ input: UnsafeBufferPointer<Int>) -> UniqueDeque<Int> {
  var deque = UniqueDeque<Int>()
  for i in input {
    deque.append(i)
  }
  return deque
}

@inline(never)
fileprivate func appendReserveCapacity(_ input: UnsafeBufferPointer<Int>) -> UniqueDeque<Int> {
  var deque = UniqueDeque<Int>(minimumCapacity: input.count)
  for i in input {
    deque.append(i)
  }
  return deque
}

@inline(never)
fileprivate func prepend(_ input: UnsafeBufferPointer<Int>) -> UniqueDeque<Int> {
  var deque = UniqueDeque<Int>()
  for i in input {
    deque.prepend(i)
  }
  return deque
}

@inline(never)
fileprivate func prependReserveCapacity(_ input: UnsafeBufferPointer<Int>) -> UniqueDeque<Int> {
  var deque = UniqueDeque<Int>(minimumCapacity: input.count)
  for i in input {
    deque.prepend(i)
  }
  return deque
}

@inline(never)
fileprivate func randomInsertions(_ insertions: UnsafeBufferPointer<Int>) -> UniqueDeque<Int> {
  var deque = UniqueDeque<Int>()
  for i in insertions.indices {
    deque.insert(i, at: insertions[i])
  }
  return deque
}

@inline(never)
fileprivate func sequentialIteration(_ deque: borrowing UniqueDeque<Int>) {
  for i in deque.indices {
    blackHole(deque[i])
  }
}

extension Benchmark {
  public mutating func addUniqueDequeBenchmarks() {
    self.addSimpleExcludingDestruction(
      title: "UniqueDeque<Int> append",
      input: [Int].self
    ) { input in
      var result: UniqueDeque<Int>? = nil
      input.withUnsafeBufferPointer {
        result = append($0)
      }
      return result.take()!
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueDeque<Int> append, reserving capacity",
      input: [Int].self
    ) { input in
      var result: UniqueDeque<Int>? = nil
      input.withUnsafeBufferPointer {
        result = appendReserveCapacity($0)
      }
      return result.take()!
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueDeque<Int> prepend",
      input: [Int].self
    ) { input in
      var result: UniqueDeque<Int>? = nil
      input.withUnsafeBufferPointer {
        result = prepend($0)
      }
      return result.take()!
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueDeque<Int> prepend, reserving capacity",
      input: [Int].self
    ) { input in
      var result: UniqueDeque<Int>? = nil
      input.withUnsafeBufferPointer {
        result = prependReserveCapacity($0)
      }
      return result.take()!
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueDeque<Int> random insertions",
      input: Insertions.self
    ) { insertions in
      var result: UniqueDeque<Int>? = nil
      insertions.values.withUnsafeBufferPointer {
        result = randomInsertions($0)
      }
      return result.take()!
    }

    self.add(
      title: "UniqueDeque<Int> sequential iteration",
      input: [Int].self
    ) { input in
      let deque = UniqueDeque(copying: input)
      return { timer in
        sequentialIteration(deque)
      }
    }

    self.addDestruction(
      title: "UniqueDeque<Int> deinit",
      input: [Int].self
    ) { input in
      var d = UniqueDeque<Int>(minimumCapacity: input.count)
      for i in input {
        d.append(i)
      }
      return d
    }

    self.addDestruction(
      title: "UniqueDeque<String> deinit",
      input: [Int].self
    ) { input in
      var d = UniqueDeque<String>(minimumCapacity: input.count)
      for i in input {
        d.append(String(i))
      }
      return d
    }
  }
}
