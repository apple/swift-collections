//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2024 - 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

#if COLLECTIONS_FOUNDATION_TOOLCHAIN_MODULE
import _FoundationCollections
#elseif COLLECTIONS_SINGLE_MODULE
import Collections
#else
import SpanPreview
#endif

#if compiler(>=6.4) && UnstableContainersPreview

/// A type that supplies the values of an in-place consumable sequence through
/// a series of `InputSpan` instances. This iterator-like construct allows
/// directly consuming elements from some container's storage, in bulk,
/// without requiring them to be moved into any temporary buffer.
///
/// Drains are inherently also producers -- they can produce items by simply
/// moving their consumable contents to the client-supplied series of
/// output spans.
@available(SwiftStdlib 5.0, *)
public protocol Drain<Element>: CountedProducer, ~Copyable, ~Escapable
where Element: ~Copyable, Failure == Never
{
  /// Returns the next span of consumable items in the sequence underlying this
  /// drain, of at most the specified maximum count.
  ///
  /// Repeatedly calling this method returns, in order, all the elements of the
  /// underlying consumable sequence. As soon as the sequence has run out of
  /// elements, all subsequent calls return empty spans.
  ///
  /// While the returned input spans exist, they continue to mutate the drain,
  /// extending the exclusive access initiated by the call to
  /// `drainNext(maxCount:)`. To call this (or any other) method again, the
  /// returned input span needs to be consumed or otherwise destroyed.
  ///
  /// Once this method returns, the contents of the resulting input span are
  /// already destined for consumption, either gradually by invoking explicit
  /// methods such as `InputSpan.popFirst`, or all at once when
  /// the input span is destroyed. There is no way to "put items back" into
  /// the consumable sequence, other than by moving them into a
  /// temporary location and later reinserting them into the underlying
  /// construct through some type-specific operations.
  ///
  /// - Parameter maxCount: The maximum number of items that the client
  ///       is prepared to consume. This must be a positive integer.
  /// - Returns: An input span of at most the specified maximum count,
  ///       containing the next elements of the underlying consumable sequence.
  ///       This method returns an empty span to indicate that it has reached
  ///       the end of the sequence.
  @_lifetime(&self)
  @_lifetime(self: copy self)
  mutating func drainNext(maxCount: Int) -> InputSpan<Element>
  // TODO: The primary use case does not need this to throw; do we need to allow that?
  // Note: making this failable is not entirely straightforward, as there is no
  // easy way to signal partial success -- conforming implementations
  // would likely need to store errors they encounter midway through a
  // chunk and report them at the beginning of the next iteration.
  // I take this as an indication that we don't need to do that.
  // (Contrast with this `Producer.generate(into:)`; the shape of that method
  // allows it to partially populate its client-supplied target and still
  // report an error.)
  //
  // Note: We can also express this with a higher-order shape:
  //
  //     mutating func drainNext<E: Error, R: ~Copyable>(
  //       _ body: (inout InputSpan<Element>) throws(E) -> R
  //     ) throws(E) -> R
  //
  // This would allow partial consumption, eliminating the need for
  // `maxCount`, but at the cost of having to deal with closures --
  // it can be tricky to elegantly flow data/control in & out higher-order
  // functions. Allowing the function argument to throw also precludes
  // the drain itself from throwing, unless they are both required
  // to use the same error type, which would be impractical.
}

@available(SwiftStdlib 5.0, *)
extension Drain where Self: ~Copyable & ~Escapable, Element: ~Copyable  {
  /// Returns the next span of consumable items in the sequence underlying this
  /// drain, of an arbitrarily large count.
  ///
  /// Repeatedly calling this method returns, in order, all the elements of the
  /// underlying consumable sequence. As soon as the sequence has run out of
  /// elements, all subsequent calls return empty spans.
  ///
  /// While the returned input spans exist, they continue to mutate the drain,
  /// extending the exclusive access initiated by the call to
  /// `drainNext()`. To call this (or any other) method again, the
  /// returned input span needs to be consumed or otherwise destroyed.
  ///
  /// Once this method returns, the contents of the resulting input span are
  /// already destined for consumption, either gradually by invoking explicit
  /// methods such as `InputSpan.popFirst`, or all at once when
  /// the input span is destroyed. There is no way to "put items back" into
  /// the consumable sequence, other than by moving them into a
  /// temporary location and later reinserting them into the underlying
  /// construct through some type-specific operations.
  ///
  /// - Returns: An input span containing the next elements of the underlying
  ///       consumable sequence. This method returns an empty span to indicate
  ///       that it has reached the end of the sequence.
  @_lifetime(&self)
  @_lifetime(self: copy self)
  @_transparent
  public mutating func drainNext() -> InputSpan<Element> {
    drainNext(maxCount: Int.max)
  }

  /// Generate the next batch of items into the supplied output span instance,
  /// which must have room for at least one new element.
  ///
  /// Repeatedly calling this method produces, in order, all the elements of the
  /// underlying generative sequence. As soon as the sequence has run out of
  /// elements, all subsequent calls return zero without appending any new
  /// items to their target. This method is guaranteed to fully populate the
  /// given output span unless it reaches the end of the producer.
  ///
  /// The ownership of all generated elements is transferred to the caller of
  /// this method -- it can arbitrarily store, mutate, consume or discard them
  /// as needed, even across invocations of this method, or after the producer
  /// is destroyed.
  ///
  /// The method returns the number of items it successfully appended to the
  /// span, making it easy to determine/measure forward progress.
  ///
  /// - Parameter target: An output span ready to take newly generated items.
  ///     On return, `target.isFull` is true unless the producer has reached its
  ///     end.
  /// - Returns: The number of elements that the operation appended to `target`.
  @inlinable
  @_lifetime(target: copy target)
  public mutating func generate(
    into target: inout OutputSpan<Element>
  ) throws(Never) -> Int {
    var c = 0
    while !target.isFull {
      var source = self.drainNext(maxCount: target.freeCapacity)
      guard !source.isEmpty else { break }
      c += source.count
      target._append(moving: &source)
    }
    return c
  }

  /// Skip the given number items in the underlying generative sequence,
  /// decreasing it by the number of items successfully skipped before hitting
  /// the end of the sequence.
  ///
  /// This is equivalent to generating the same number of items then immediately
  /// discarding them, except it may avoid the overhead of actually
  /// materializing the elements.
  ///
  /// As soon as the producer has run out of items, all subsequent calls to
  /// this method stop decrementing `n`.
  ///
  /// The default implementation of this method repeatedly calls
  /// `drainNext(maxCount:)`, immediately discarding the items it returns.
  /// Conforming types are encouraged to replace this default approach with a
  /// more efficient implementation whenever it is possible to do so.
  ///
  /// - Parameter n: The number of items to skip. This must not be negative.
  ///     This method decrements this value by the number of items it
  ///     successfully skipped before returning.
  @inlinable
  @_lifetime(self: copy self)
  public mutating func skip(by n: inout Int) {
    // FIXME: Compiler crash when this declares throws(Failure)
    precondition(n >= 0, "Cannot skip a negative number of elements")
    while n > 0 {
      let span = drainNext(maxCount: n)
      guard !span.isEmpty else { return }
      n &-= span.count
    }
  }
}

#endif
