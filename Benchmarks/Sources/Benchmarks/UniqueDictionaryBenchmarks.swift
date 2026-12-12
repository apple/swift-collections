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

import CollectionsBenchmark
import BasicContainers

#if compiler(>=6.4)
/// Do nothing and immediately return.
///
/// Some compiler optimizations can eliminate operations whose results don't
/// get used, and this could potentially interfere with the accuracy of a
/// benchmark. To defeat these optimizations, pass such unused results to
/// this function so that the compiler considers them used.
@inline(never)
@_optimize(none)
fileprivate func blackHole(_ value: borrowing UniqueDictionary<Int, Int>) {}

#endif

extension Benchmark {
  public mutating func addUniqueDictionaryBenchmarks() {
#if compiler(>=6.4)
    guard #available(SwiftStdlib 6.4, *) else { return }

    self.add(
      title: "UniqueDictionary<Int, Int> value(forKey:), successful lookups",
      input: ([Int], [Int]).self
    ) { input, lookups in
      var builder = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
      for i in input {
        builder.insertValue(2 * i, forKey: i)
      }
      // Capturing a `let` avoids dynamic exclusivity checks.
      let d = builder
      return { timer in
        for i in lookups {
          precondition(d.value(forKey: i)?.value == 2 * i)
        }
      }
    }

    self.add(
      title: "UniqueDictionary<Int, Int> value(forKey:), unsuccessful lookups",
      input: ([Int], [Int]).self
    ) { input, lookups in
      var builder = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
      for i in input {
        builder.insertValue(2 * i, forKey: i)
      }
      // Capturing a `let` avoids dynamic exclusivity checks.
      let d = builder
      let c = input.count
      return { timer in
        for i in lookups {
          precondition(d.value(forKey: i + c) == nil)
        }
      }
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueDictionary<Int, Int> insertValue(_:forKey:)",
      input: [Int].self
    ) { input in
      var d = UniqueDictionary<Int, Int>()
      for i in input {
        precondition(d.insertValue(2 * i, forKey: i) == nil)
      }
      precondition(d.count == input.count)
      return d
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueDictionary<Int, Int> insertValue(_:forKey:), reserving capacity",
      input: [Int].self
    ) { input in
      var d = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
      for i in input {
        precondition(d.insertValue(2 * i, forKey: i) == nil)
      }
      precondition(d.count == input.count)
      return d
    }

    self.add(
      title: "UniqueDictionary<Int, Int> updateValue(_:forKey:), existing",
      input: ([Int], [Int]).self
    ) { input, lookups in
      return { timer in
        var d = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
        for i in input {
          d.insertValue(2 * i, forKey: i)
        }
        timer.measure {
          for i in lookups {
            precondition(d.updateValue(0, forKey: i) != nil)
          }
        }
        precondition(d.count == input.count)
        blackHole(d)
      }
    }

    self.add(
      title: "UniqueDictionary<Int, Int> updateValue(_:forKey:), insert",
      input: ([Int], [Int]).self
    ) { input, lookups in
      return { timer in
        var d = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
        for i in input {
          d.insertValue(2 * i, forKey: i)
        }
        timer.measure {
          for i in lookups {
            precondition(d.updateValue(0, forKey: input.count + i) == nil)
          }
        }
        precondition(d.count == 2 * input.count)
        blackHole(d)
      }
    }

    self.add(
      title: "UniqueDictionary<Int, Int> random removals (existing keys)",
      input: ([Int], [Int]).self
    ) { input, lookups in
      return { timer in
        var d = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
        for i in input {
          d.insertValue(2 * i, forKey: i)
        }
        timer.measure {
          for i in lookups {
            precondition(d.removeValue(forKey: i) != nil)
          }
        }
        precondition(d.count == 0)
        blackHole(d)
      }
    }

    self.add(
      title: "UniqueDictionary<Int, Int> random removals (missing keys)",
      input: ([Int], [Int]).self
    ) { input, lookups in
      return { timer in
        let c = input.count
        var d = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
        for i in input {
          d.insertValue(2 * i, forKey: c + i)
        }
        timer.measure {
          for i in lookups {
            precondition(d.removeValue(forKey: i) == nil)
          }
        }
        precondition(d.count == input.count)
        blackHole(d)
      }
    }

    self.add(
      title: "UniqueDictionary<Int, Int> sliding window (remove oldest, insert new)",
      input: [Int].self
    ) { input in
      return { timer in
        let c = input.count
        var d = UniqueDictionary<Int, Int>()
        for i in input {
          d.insertValue(2 * i, forKey: i)
        }
        timer.measure {
          for i in input {
            precondition(d.removeValue(forKey: i) != nil)
            d.insertValue(2 * i, forKey: c + i)
          }
        }
        precondition(d.count == c)
        blackHole(d)
      }
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueDictionary<Int, Int> insert with interspersed removals",
      input: [Int].self
    ) { input in
      var d = UniqueDictionary<Int, Int>()
      var oldest = 0
      for (j, i) in input.enumerated() {
        d.insertValue(2 * i, forKey: i)
        if j & 1 == 1 {
          precondition(d.removeValue(forKey: input[oldest]) != nil)
          oldest += 1
        }
      }
      precondition(d.count == input.count - input.count / 2)
      return d
    }

    self.addDestruction(
      title: "UniqueDictionary<Int, Int> deinit",
      input: [Int].self
    ) { input in
      var d = UniqueDictionary<Int, Int>(minimumCapacity: input.count)
      for i in input {
        d.insertValue(2 * i, forKey: i)
      }
      return d
    }

    self.addDestruction(
      title: "UniqueDictionary<Int, String> deinit",
      input: [Int].self
    ) { input in
      var d = UniqueDictionary<Int, String>(minimumCapacity: input.count)
      for i in input {
        d.insertValue(String(2 * i), forKey: i)
      }
      return d
    }

    self.add(
      title: "UniqueDictionary<Int, Int> sequential iteration, indices",
      input: Int.self
    ) { size in
      var builder = UniqueDictionary<Int, Int>()
      for i in 0 ..< size {
        builder.insertValue(2 * i, forKey: i)
      }
      let d = builder
      return { timer in
        var i = d.startIndex
        let end = d.endIndex
        while i != end {
          blackHole(d[i].value)
          i = d.index(after: i)
        }
      }
    }

    self.add(
      title: "UniqueDictionary<Int, Int>.Keys sequential iteration",
      input: Int.self
    ) { size in
      var builder = UniqueDictionary<Int, Int>()
      for i in 0 ..< size {
        builder.insertValue(2 * i, forKey: i)
      }
      let d = builder
      return { timer in
        d.withKeys { keys in
          var it = keys.makeBorrowingIterator()
          while true {
            let span = it.nextSpan()
            if span.isEmpty { break }
            for i in span.indices {
              blackHole(span[i])
            }
          }
        }
      }
    }
#endif
  }
}
