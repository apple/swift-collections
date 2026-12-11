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
import HeapModule
import CppBenchmarks

extension Benchmark {
  public mutating func addHeapBenchmarks() {
    self.addSimpleExcludingDestruction(
      title: "Heap<Int> init from range",
      input: Int.self
    ) { size in
      return Heap(0..<size)
    }

    self.addSimpleExcludingDestruction(
      title: "Heap<Int> init from buffer",
      input: [Int].self
    ) { input in
      return Heap(input)
    }

    self.addSimpleExcludingDestruction(
      title: "Heap<Int> insert",
      input: [Int].self
    ) { input in
      var queue = Heap<Int>()
      for i in input {
        queue.insert(i)
      }
      precondition(queue.count == input.count)
      return queue
    }

    self.add(
      title: "Heap<Int> insert(contentsOf:)",
      input: ([Int], [Int]).self
    ) { (existing, new) in
      return { timer in
        var queue = Heap(existing)
        timer.measure {
          queue.insert(contentsOf: new)
        }
        precondition(queue.count == existing.count + new.count)
        blackHole(queue)
      }
    }

    self.add(
      title: "Heap<Int> popMax",
      input: [Int].self
    ) { input in
      return { timer in
        var queue = Heap(input)
        timer.measure {
          while let max = queue.popMax() {
            blackHole(max)
          }
        }
        precondition(queue.isEmpty)
        blackHole(queue)
      }
    }

    self.add(
      title: "Heap<Int> popMin",
      input: [Int].self
    ) { input in
      return { timer in
        var queue = Heap(input)
        timer.measure {
          while let min = queue.popMin() {
            blackHole(min)
          }
        }
        precondition(queue.isEmpty)
        blackHole(queue)
      }
    }

    self.addDestruction(
      title: "Heap<Int> deinit",
      input: [Int].self
    ) { input in
      return Heap(input.lazy.map { $0 })
    }

    self.addDestruction(
      title: "Heap<String> deinit",
      input: [Int].self
    ) { input in
      return Heap(input.lazy.map { String($0) })
    }
  }
}
