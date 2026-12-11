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
fileprivate func blackHole(_ value: borrowing UniqueSet<Int>) {}

#endif

extension Benchmark {
  public mutating func addUniqueSetBenchmarks() {
#if compiler(>=6.4)
    self.add(
      title: "UniqueSet<Int> successful contains",
      input: ([Int], [Int]).self
    ) { input, lookups in
      var builder = UniqueSet<Int>(minimumCapacity: input.count)
      for i in input {
        builder.insert(i)
      }
      // Capturing a `let` avoids dynamic exclusivity checks.
      let set = builder
      return { timer in
        for i in lookups {
          precondition(set.contains(i))
        }
      }
    }

    self.add(
      title: "UniqueSet<Int> unsuccessful contains",
      input: ([Int], [Int]).self
    ) { input, lookups in
      var builder = UniqueSet<Int>(minimumCapacity: input.count)
      for i in input {
        builder.insert(i)
      }
      // Capturing a `let` avoids dynamic exclusivity checks.
      let set = builder
      let lookups = lookups.map { $0 + input.count }
      return { timer in
        for i in lookups {
          precondition(!set.contains(i))
        }
      }
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueSet<Int> insert",
      input: [Int].self
    ) { input in
      var set = UniqueSet<Int>()
      for i in input {
        precondition(set.insert(i) == nil)
      }
      precondition(set.count == input.count)
      return set
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueSet<Int> insert, reserving capacity",
      input: [Int].self
    ) { input in
      var set = UniqueSet<Int>(minimumCapacity: input.count)
      for i in input {
        precondition(set.insert(i) == nil)
      }
      precondition(set.count == input.count)
      return set
    }

    self.add(
      title: "UniqueSet<Int> remove",
      input: ([Int], [Int]).self
    ) { input, removals in
      return { timer in
        var set = UniqueSet<Int>(minimumCapacity: input.count)
        for i in input {
          set.insert(i)
        }
        timer.measure {
          for i in removals {
            precondition(set.remove(i) != nil)
          }
        }
        precondition(set.isEmpty)
        blackHole(set)
      }
    }

    self.add(
      title: "UniqueSet<Int> update(with:), existing",
      input: ([Int], [Int]).self
    ) { input, lookups in
      return { timer in
        var set = {
          var s = UniqueSet<Int>(minimumCapacity: input.count)
          for i in input { s.insert(i) }
          return s
        }()
        timer.measure {
          for i in lookups {
            precondition(set.update(with: i) != nil)
          }
        }
        precondition(set.count == input.count)
        blackHole(set)
      }
    }

    self.add(
      title: "UniqueSet<Int> update(with:), insert",
      input: ([Int], [Int]).self
    ) { input, lookups in
      return { timer in
        var set = {
          var s = UniqueSet<Int>(minimumCapacity: input.count)
          for i in input { s.insert(i) }
          return s
        }()
        timer.measure {
          for i in lookups {
            precondition(set.update(with: input.count + i) == nil)
          }
        }
        precondition(set.count == 2 * input.count)
        blackHole(set)
      }
    }

    self.add(
      title: "UniqueSet<Int> sliding window (remove oldest, insert new)",
      input: [Int].self
    ) { input in
      return { timer in
        let c = input.count
        var set = UniqueSet<Int>()
        for i in input {
          set.insert(i)
        }
        timer.measure {
          for i in input {
            precondition(set.remove(i) != nil)
            set.insert(c + i)
          }
        }
        precondition(set.count == c)
        blackHole(set)
      }
    }

    self.addSimpleExcludingDestruction(
      title: "UniqueSet<Int> insert with interspersed removals",
      input: [Int].self
    ) { input in
      var set = UniqueSet<Int>()
      var oldest = 0
      for (j, i) in input.enumerated() {
        set.insert(i)
        if j & 1 == 1 {
          precondition(set.remove(input[oldest]) != nil)
          oldest += 1
        }
      }
      precondition(set.count == input.count - input.count / 2)
      return set
    }

    self.addDestruction(
      title: "UniqueSet<Int> deinit",
      input: [Int].self
    ) { input in
      var set = UniqueSet<Int>(minimumCapacity: input.count)
      for item in input.lazy.map({ $0 }) {
        set.insert(item)
      }
      return set
    }

    self.addDestruction(
      title: "UniqueSet<String> deinit",
      input: [Int].self
    ) { input in
      var set = UniqueSet<String>(minimumCapacity: input.count)
      for item in input.lazy.map({ String($0) }) {
        set.insert(item)
      }
      return set
    }

    self.add(
      title: "UniqueSet<Int> sequential iteration",
      input: Int.self
    ) { size in
      var builder = UniqueSet<Int>()
      for i in 0 ..< size {
        builder.insert(i)
      }
      let set = builder
      return { timer in
        var it = set.makeBorrowingIterator()
        while true {
          let span = it.nextSpan()
          if span.isEmpty { break }
          for i in span.indices {
            blackHole(span[i])
          }
        }
      }
    }

    self.add(
      title: "UniqueSet<Int> sequential iteration, indices",
      input: Int.self
    ) { size in
      var builder = UniqueSet<Int>()
      for i in 0 ..< size {
        builder.insert(i)
      }
      let set = builder
      return { timer in
        var i = set.startIndex
        let end = set.endIndex
        while i != end {
          blackHole(set[i])
          i = set.index(after: i)
        }
      }
    }
#endif
  }
}
