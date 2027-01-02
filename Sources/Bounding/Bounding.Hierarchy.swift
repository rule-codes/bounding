public import Ordinal

extension Bounding {
    public struct Hierarchy<Scalar: BinaryFloatingPoint & Sendable>: Sendable {
        public let nodes: [Node]
        public let order: [Int]

        @inlinable
        public init(_ boxes: [Bounding.Box<Scalar>]) {
            var items = boxes.enumerated().map { Item(number: $0.offset, box: $0.element) }
            var nodes: [Node] = []
            nodes.reserveCapacity(Swift.max(2 * boxes.count, 1))
            if !items.isEmpty {
                Self.build(items.indices, &items, &nodes, level: 0)
            }
            self.nodes = nodes
            self.order = items.map({ $0.number })
        }
    }
}

extension Bounding.Hierarchy {
    @inlinable
    static func build(_ range: Range<Int>, _ items: inout [Item], _ nodes: inout [Node], level: Int) {
        var bounds = Bounding.Box<Scalar>.nothing
        var centres = Bounding.Box<Scalar>.nothing
        for item in items[range] {
            bounds = bounds.union(item.box)
            centres = centres.union(Bounding.Box(lower: item.centre, upper: item.centre))
        }
        let here = nodes.count
        nodes.append(Node(box: bounds, first: range.lowerBound, count: range.count, second: 0))
        let extent = centres.upper - centres.lower
        guard range.count > 4, extent[0] > 0 || extent[1] > 0 || extent[2] > 0 else { return }
        let middle: Int
        if level < 32, let cut = Cut(items[range], from: centres.lower, across: extent) {
            middle = cut.partition(&items, in: range)
        } else {
            let longest: Finite.Ordinal<3> = extent[0] >= extent[1] && extent[0] >= extent[2] ? 0 : (extent[1] >= extent[2] ? 1 : 2)
            items[range].sort { $0.centre[longest] < $1.centre[longest] }
            middle = range.lowerBound + range.count / 2
        }
        build(range.lowerBound..<middle, &items, &nodes, level: level &+ 1)
        let second = nodes.count
        build(middle..<range.upperBound, &items, &nodes, level: level &+ 1)
        nodes[here] = Node(box: bounds, first: range.lowerBound, count: 0, second: second)
    }
}

extension Bounding.Hierarchy {
    @inlinable
    public func candidates(overlapping box: Bounding.Box<Scalar>) -> [Int] {
        var found: [Int] = []
        var index = 0
        while index < nodes.count {
            let node = nodes[index]
            guard node.box.overlaps(box) else {
                var last = index
                while nodes[last].count == 0 { last = nodes[last].second }
                index = last + 1
                continue
            }
            found.append(contentsOf: order[node.first..<(node.first + node.count)].reversed())
            index += 1
        }
        found.reverse()
        return found
    }
}

extension Bounding.Hierarchy {
    @inlinable
    public func nearest(
        from origin: Vector<3, Scalar>,
        along direction: Vector<3, Scalar>,
        before limit: Scalar = .infinity,
        hit: (_ primitive: Int, _ before: Scalar) -> Scalar?
    ) -> (primitive: Int, distance: Scalar)? {
        guard !nodes.isEmpty else { return nil }
        let inverse = Vector<3, Scalar>([1 / direction[0], 1 / direction[1], 1 / direction[2]])
        var best: (primitive: Int, distance: Scalar)?
        Self.walk(
            from: 0,
            origin: origin,
            inverse: inverse,
            before: limit,
            box: { nodes[$0].box },
            node: { nodes[$0].count > 0 ? (nodes[$0].first, nodes[$0].count) : (nodes[$0].second, 0) },
            hit: { position, reach in
                let primitive = order[position]
                guard let distance = hit(primitive, reach), distance < reach else { return nil }
                best = (primitive, distance)
                return distance
            }
        )
        return best
    }

    @inlinable
    @inline(__always)
    @discardableResult
    public static func walk(
        from root: Ordinal,
        origin: Vector<3, Scalar>,
        inverse: Vector<3, Scalar>,
        before limit: Scalar = .infinity,
        box: (_ node: Int) -> Bounding.Box<Scalar>,
        node: (_ node: Int) -> (first: Int, count: Int),
        hit: (_ position: Int, _ reach: Scalar) -> Scalar?
    ) -> Scalar {
        let root = Int(bitPattern: root)
        var reach = limit
        guard let entry = box(root).entry(from: origin, inverse: inverse) else { return reach }
        var nodes = InlineArray<64, Int>(repeating: 0)
        var entries = InlineArray<64, Scalar>(repeating: 0)
        nodes[0] = root
        entries[0] = entry
        var depth = 1
        while depth > 0 {
            depth &-= 1
            let index = nodes[depth]
            guard entries[depth] < reach else { continue }
            let (first, count) = node(index)
            if count > 0 {
                var position = first
                while position < first &+ count {
                    if let distance = hit(position, reach), distance < reach { reach = distance }
                    position &+= 1
                }
                continue
            }
            let near = index &+ 1
            let far = first
            let nearEntry = box(near).entry(from: origin, inverse: inverse) ?? .infinity
            let farEntry = box(far).entry(from: origin, inverse: inverse) ?? .infinity
            let later = nearEntry <= farEntry ? (far, farEntry) : (near, nearEntry)
            let sooner = nearEntry <= farEntry ? (near, nearEntry) : (far, farEntry)
            if later.1 < reach, depth < 64 {
                nodes[depth] = later.0
                entries[depth] = later.1
                depth &+= 1
            }
            if sooner.1 < reach, depth < 64 {
                nodes[depth] = sooner.0
                entries[depth] = sooner.1
                depth &+= 1
            }
        }
        return reach
    }
}

extension Bounding.Hierarchy: Swift.Equatable where Scalar: Swift.Equatable {}
extension Bounding.Hierarchy: Swift.Hashable where Scalar: Swift.Hashable {}
