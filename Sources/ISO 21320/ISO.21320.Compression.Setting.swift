extension ISO.`21320`.Compression {

    /// Whether an entry may be deflated when it is added to an archive.
    ///
    /// With `.enabled`, an entry is deflated only when that makes it smaller.
    /// Otherwise, and for every empty entry, it is stored.
    public enum Setting: Sendable, Hashable {

        case enabled

        case disabled
    }
}
