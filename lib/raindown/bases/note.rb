# frozen_string_literal: true

require_relative '../file_times'
require_relative '../utils'
require_relative '../wiki_links'

module Raindown
  module Bases
    # A listed note as a base's filters and columns see it with its file's name and folder and tags and links.
    class Note
      def initialize(page)
        @page = page
      end

      def path
        @page.path.to_s
      end

      def in_folder?(folder)
        path.start_with?("#{folder.delete_prefix('/').delete_suffix('/')}/")
      end

      # Whether it has any of the tags or a tag nested in one like reading/next in reading.
      def tag?(*tags)
        tags.map { it.delete_prefix('#') }.any? { |tag| Array(@page[:tags]).any? { it == tag || it.to_s.start_with?("#{tag}/") } }
      end

      def link?(name)
        stem = name.downcase.delete_suffix('.md')
        links.any? { it == stem || it.end_with?("/#{stem}") }
      end

      def property?(name)
        @page.metadata.key?(name.delete_prefix('note.').to_sym)
      end

      # A property like note.status or status or one of its file's like file.name.
      def value(property)
        return file_value(property.delete_prefix('file.')) if property.start_with?('file.')

        @page[property.delete_prefix('note.')]
      end

      def link
        destination = path.match?(/\s/) ? "<#{path}>" : path
        "[#{(@page.title || File.basename(path, '.*')).to_s.gsub(/[\[\]]/) { "\\#{it}" }}](#{destination})"
      end

      private

      def file_value(field)
        case field
        when 'name' then File.basename(path)
        when 'basename' then File.basename(path, '.*')
        when 'path' then path
        when 'folder' then File.dirname(path).sub(/\A\.\z/, '/')
        when 'ext' then File.extname(path).delete_prefix('.')
        else file_detail(field)
        end
      end

      def file_detail(field)
        case field
        when 'tags' then Array(@page[:tags])
        when 'size' then File.size(@page.file_path)
        when 'ctime' then FileTimes.created(@page.file_path)
        when 'mtime' then FileTimes.modified(@page.file_path)
        end
      end

      # The notes it links to by name like meeting notes for [[Meeting notes#Decisions]].
      def links
        @links ||= WikiLinks.links(Utils.read_markdown(@page.file_path)).map { it[1].strip.downcase.delete_suffix('.md') }
      end
    end
  end
end
