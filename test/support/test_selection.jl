module TestSelection
const DOMAINS = (:products, :structured, :compositions, :enzyme_factorizations,
                 :enzyme, :contracts, :other)

function selected(tags, tier, domain, required)
    # Tiers are exclusive: selecting sweeps or codegen never silently adds
    # the default suite. Domain and required-tag filters then narrow that tier.
    actual = :codegen in tags ? :codegen : :sweep in tags ? :sweep : :default
    return actual === tier && (domain === nothing || domain in tags) &&
           (required === nothing || required in tags)
end
end
