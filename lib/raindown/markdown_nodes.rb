# frozen_string_literal: true

require_relative 'front_matter'
require_relative 'node'
require_relative 'variables'

module Raindown
  # Markdown Components, the .md and .rd files in a project's .raindown folder named like a component, like BookCard.md,
  # which write their Markdown with their props as variables, so they need no code:
  #   ---                          BookCard: title: Dune rating: 5
  #   rating: 0
  #   ---
  #   **{title}** {rating}/5
  # Its front matter is its props' defaults, and a value before its props, like Dune in BookCard: Dune, is {value}.
  # Its template is read each time it's written, so changing it changes the next render.
  module MarkdownNodes
    EXTENSIONS = %w[.md .rd].freeze
    NAME = /\A[A-Z]\w*\z/

    module_function

    # Its templates are read as they're written, so loading one can't fail, and there are never errors to give. The
    # folder loaded last has the name, so each reads its own folder's template, not one loaded before from another.
    def load(folder)
      Dir.glob(EXTENSIONS.map { "*#{it}" }, base: folder).each do |file|
        name = File.basename(file, '.*')
        node_classes[name] = MarkdownNode.for(name:, path: File.join(folder, file)) if name.match?(NAME)
      end
      []
    end

    # Whether a file is a Markdown Component, by its extension and name, so .raindown/data/blueprints.md isn't one.
    def file?(path)
      EXTENSIONS.include?(File.extname(path)) && File.basename(path, '.*').match?(NAME)
    end

    def node_class(name)
      node_classes[name]
    end

    def node_classes
      @node_classes ||= {}
    end
  end

  # A Markdown Component, made with its props, which writes its template's Markdown.
  class MarkdownNode < Node
    # What's between a write-in component's tags as HTML, which its template's <{ :slot }> renders.
    Slot = Data.define(:html) do
      def children
        [self]
      end

      def parent_binding
        nil
      end

      def slot_node
        nil
      end

      def render(**)
        html
      end
    end

    def self.for(name:, path:)
      Class.new(self) do
        define_singleton_method(:name) { name }
        define_singleton_method(:path) { path }
      end
    end

    def initialize(value = nil, **props)
      super()
      @props = props
      @props = { value:, **props } unless value.nil?
    end

    # Braces that the template pass hid, in its code or its props' values, are written back as braces.
    # The template pass loads here, as it loads nodes itself.
    def rewrite(document: '', metadata: NoMetadata, bare: false, slot: '')
      require_relative 'pre_renderer'
      defaults, template = FrontMatter.parse(File.read(self.class.path))
      context = Context.new(document:, metadata:, bare:)
      variables = Variables.new(defaults.merge(@props))
      markdown = PreRenderer.render(template, variables:, context:, slot: Slot.new(slot))
      Variables.unwrap(markdown.sub(/\A(?:[ \t]*\n)+/, '').rstrip)
    end
  end
end
