# Ruby's YAML loader resolves aliases before checking the job matrices.
require "yaml"
require "json"
root = File.expand_path("..", __dir__)
yaml = File.read(File.join(root, ".github/workflows/CI.yml"), encoding: "UTF-8")
jobs = YAML.safe_load(yaml, aliases: true).fetch("jobs")
selection = File.read(File.join(root, "test/support/test_selection.jl"), encoding: "UTF-8")
domains = selection.match(/const DOMAINS\s*=\s*\(([^)]*)\)/)[1].scan(/:(\w+)/).flatten.sort
def commands(job)
  job.fetch("steps").map { |step| step["run"] || step.dig("with", "test_args") }.compact.join(" ")
end

%w[test weekly-test].each do |name|
  job = jobs.fetch(name)
  groups = job.dig("strategy", "matrix", "domain").group_by { |entry| entry.fetch("group") }
  raise "#{name} has missing or extra domains" unless groups.keys.sort == domains
  groups.each do |group, entries|
    n = entries.size
    expected = (1..n).map { |i| "#{i}/#{n}" }
    raise "#{name} #{group} has invalid shards" unless entries.map { |e| e.fetch("shard") }.sort == expected.sort
  end
  %w[group shard].each do |field|
    raise "#{name} ignores #{field}" unless commands(job).match?(/--#{field}=\$\{\{\s*matrix.domain.#{field}\s*\}\}/)
  end
end
sweeps = jobs.fetch("sweeps")
n = commands(sweeps).match(/--shard=\$\{\{\s*matrix.shard\s*\}\}\/(\d+)/)[1].to_i
raise "incomplete sweep" unless n > 0 && sweeps.dig("strategy", "matrix", "shard").sort == (1..n).to_a
raise "missing sweep mode" unless commands(sweeps).include?("--sweep")
harness = jobs.fetch("harness")
parts = harness.dig("strategy", "matrix", "include")
raise "missing or duplicate harness extras" unless parts.count { |part| part.fetch("extras") } == 1
suites = parts.map { |part| part.fetch("suites") }
raise "invalid harness suites" unless suites.flat_map(&:split).sort == %w[composed gemm level1 level2 syrk]
raise "unused harness matrix" unless harness.dig("env", "SUITES") == '${{ matrix.suites }}' &&
                                     commands(harness).include?('for suite in $SUITES')
raise "missing allocation checks" unless jobs.values.any? { |job| commands(job).include?("--tag=allocation") }

image = jobs.fetch("image")
# The image job stops after loading the package in every step that tests.
tests = image["steps"].select do |step|
  step["uses"].to_s.start_with?("julia-actions/julia-runtest@") || step["run"].to_s.include?("Pkg.test")
end
raise "image has no load-only step" if tests.empty?
tests.each do |step|
  arguments = step["run"] || step.dig("with", "test_args")
  raise "image runs the tests" unless arguments.to_s.include?("--load-only")
end
save = image["steps"].find { |step| step["uses"].to_s.start_with?("actions/cache/save@") }.fetch("with")
# The two JSON arrays in the image expression cover scheduled and push builds.
weekly, push = image.dig("strategy", "matrix", "include").scan(/'(\[.*?\])'/).flatten.map { |s| JSON.parse(s) }
def expand(template, values)
  template.gsub(/\$\{\{\s*matrix\.(\w+)\s*\}\}/) { values.fetch($1).to_s }
end
jobs.each do |name, job|
  restores = job["steps"].select { |s| s["uses"].to_s.start_with?("actions/cache/restore@") }
  next if restores.empty? && !Array(job["needs"]).include?("image")
  raise "#{name} lacks an image dependency" unless Array(job["needs"]).include?("image") && !restores.empty?
  restores.each do |step|
    config = step.fetch("with")
    raise "#{name} restores different files" unless config["path"] == save["path"]
    versions = job.dig("strategy", "matrix", "version") || [nil]
    versions.each do |version|
      key = expand(config.fetch("key"), {"version" => version})
      prefix = expand(config.fetch("restore-keys"), {"version" => version})
      raise "#{name} has a mismatched fallback" unless key.start_with?(prefix)
      [weekly, (push if name == "test")].compact.each do |builds|
        raise "#{name} has no matching build" unless builds.any? { |build| expand(save.fetch("key"), build) == key }
      end
    end
  end
end
