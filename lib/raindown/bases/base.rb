# frozen_string_literal: true

require 'date'
require 'yaml'
require_relative '../utils'
require_relative 'filter'
require_relative 'view'

module Raindown
  # Obsidian's Bases: .base files whose views filter and sort a vault's notes, written out by List: [[Books.base]].
  module Bases
    class Unreadable < StandardError; end

    # A .base file's filters and views.
    class Base
      # The .base file in the folder or the folders in it whose name or the end of whose path is the name.
      def self.find(name, root:)
        stem = name.strip.downcase.delete_suffix('.base')
        paths = Dir.glob('**/*.base', base: root)
        path = paths.find { stem_of(it) == stem } || paths.find { stem_of(it).end_with?("/#{stem}") }
        new(File.join(root, path)) if path
      end

      def self.stem_of(path)
        path.downcase.delete_suffix('.base')
      end

      def initialize(file_path)
        yaml = YAML.safe_load(Utils.read_markdown(file_path), permitted_classes: [Date, Time])
        @yaml = yaml.is_a?(Hash) ? yaml : {}
      end

      # The view with the name or else the first as Obsidian's embeds show it.
      def view(name = nil)
        views = Array(@yaml['views'])
        found = name ? views.find { it['name'].to_s.casecmp?(name.strip) } : views.first
        return if name && !found

        View.new(found || {}, filters: Filter.from(@yaml['filters']), properties: @yaml['properties'] || {})
      end
    end
  end
end
