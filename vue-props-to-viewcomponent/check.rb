# Minimal reconstruction for a single wrapper with literal keys and one tag.
require "prism"

# A reduced component catalog, keyed by the tag passed to render_vue.
catalog = {
  "ui-badge" => {
    props: %w[label tone dismissible],
    required: %w[label],
    slots: %w[default prefix]
  }
}

def walk(node, &visit)
  yield node
  node.child_nodes.compact.each { |child| walk(child, &visit) }
end

result = Prism.parse_file(ARGV.fetch(0))
abort result.errors.map(&:message).join("\n") unless result.success?

tags, slots, optional, hashes = [], [], [], []
walk(result.value) do |node|
  case node
  when Prism::CallNode
    first = node.arguments&.arguments&.first
    if node.name == :render_vue
      abort "Review dynamic tag" unless first.is_a?(Prism::StringNode)
      tags << first.unescaped
    elsif node.name == :renders_one
      abort "Review dynamic slot" unless first.is_a?(Prism::SymbolNode)
      slots << first.unescaped
    end
  when Prism::DefNode
    next unless node.name == :initialize
    optional = Array(node.parameters&.keywords)
      .grep(Prism::OptionalKeywordParameterNode).map { |kw| kw.name.to_s }
  when Prism::InstanceVariableWriteNode
    hashes << node.value if node.name == :@props
  end
end

abort "Expected one literal tag" unless tags.size == 1
abort "Expected one literal @props hash" unless hashes.size == 1 && hashes.first.is_a?(Prism::HashNode)
sent = hashes.first.elements.map do |entry|
  unless entry.is_a?(Prism::AssocNode) && entry.key.is_a?(Prism::SymbolNode)
    abort "Review computed keys or splats"
  end
  entry.key.unescaped
end

vue = catalog.fetch(tags.first)
named = vue[:slots] - ["default"]
puts "Ruby only: #{sent - vue[:props]}"
puts "Vue only: #{vue[:props] - sent}"
puts "Required in Vue, optional in Ruby: #{vue[:required] & sent & optional}"
puts "Ruby-only slots: #{slots - named}"
puts "Vue-only slots: #{named - slots}"
