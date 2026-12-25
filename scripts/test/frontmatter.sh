#!/usr/bin/env bash
# frontmatter.sh — check the YAML frontmatter of every skill and agent (offline; needs ruby).
#
# `claude plugin validate` passes frontmatter that loses text when loaded, so check that:
#   - it parses as strict YAML (an unquoted value containing `: ` doesn't)
#   - no unquoted value is cut short by a ` #`, which starts a YAML comment
#   - it has a description, with no <tag>-like text, which claude.ai strips
#   - a skill's description is at most 1024 characters, where claude.ai cuts it
#
# Usage: frontmatter.sh [<plugin root>]   (default: this checkout)
set -euo pipefail

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"

ruby -ryaml - "$ROOT" <<'RUBY'
root = ARGV[0]
skills = Dir.glob("#{root}/skills/*/SKILL.md").sort
agents = Dir.glob("#{root}/agents/*.md").sort
abort "FAIL: no skills or no agents under #{root}" if skills.empty? || agents.empty?

failed = 0
(skills + agents).each do |path|
  errors = []
  text = File.read(path, encoding: "UTF-8")[/\A---\n(.*?\n)---\n/m, 1]
  begin
    raise "no frontmatter" unless text
    map = (YAML.parse(text) || nil)&.root
    raise "frontmatter is not a mapping" unless map.is_a?(Psych::Nodes::Mapping)

    lines = text.lines
    map.children.each_slice(2) do |key, value|
      next unless value.is_a?(Psych::Nodes::Scalar) && value.plain
      # An indented `#` on the next line cuts a wrapped value too; one at column 0 is a comment.
      rest = lines[value.end_line..-1].join[value.end_column..-1].to_s
      errors << "#{key.value}: cut short at a ` #` (use a `>-` block)" if rest =~ /\A\s*[ \t]#/
    end

    desc = map.to_ruby["description"]
    if !desc.is_a?(String) || desc.strip.empty?
      errors << "description: missing or empty"
    else
      errors << "description: has <tag>-like text" if desc =~ /<[^>]*>/
      if skills.include?(path) && desc.length > 1024
        errors << "description: #{desc.length} characters, over 1024"
      end
    end
  rescue Psych::SyntaxError, RuntimeError => e
    errors << e.message
  end

  name = path.delete_prefix("#{root}/")
  puts "ok   #{name}" if errors.empty?
  errors.each { |e| puts "FAIL #{name}: #{e}" }
  failed += 1 unless errors.empty?
end
abort "#{failed} file(s) with bad frontmatter" if failed > 0
puts "All frontmatter checks passed."
RUBY
