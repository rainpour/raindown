# frozen_string_literal: true

require_relative 'front_matter'
require_relative 'node'
require_relative 'problem'
require_relative 'utils'
require_relative 'wiki_links'
require_relative 'toc/markdown_headings'

module Raindown
  # The node behind Block: which copies a block or section or whole note from another note and keeps it up to date:
  #   Block: [[Meeting notes#^decisions]]   the paragraph or list item or table that ends with ^decisions
  #   Block: [[Meeting notes#Decisions]]    the section under the heading up to the next heading as high
  #   Block: [[Meeting notes]]              the note without its front matter
  # The link's brackets are optional like Block: Meeting notes#^decisions. Without them a name that's no note's is
  # left as it is with the lines below it so prose like "Block: 9 to 11" is never changed. Props are prose too.
  class Block < Node
    LINK = /\A([^\[\]|#\n]+)(?:#([^\[\]|\n]+))?(?:\|[^\[\]\n]*)?\z/
    BRACKETS = /\A!?\[\[(.*)\]\]\z/
    # A block ID at the end of a line like "Ship on Friday ^decisions" or on a line of its own after a table.
    BLOCK_ID = /(?:\A|[ \t])\^([\w-]+)[ \t]*\z/
    LIST_ITEM = /\A([ \t]*)(?:[-*+]|\d+[.)])[ \t]/

    def initialize(link = nil, **_prose)
      link = link.to_s.strip
      @bracketed = link.match?(BRACKETS)
      @name, @anchor = link.sub(BRACKETS, '\\1').match(LINK)&.captures&.map { it&.strip }
      super()
    end

    def rewrite(metadata: NoMetadata, written: [])
      page = WikiLinks.page_for(@name, metadata.list) if @name
      return written.map(&:chomp).join("\n") if !page && !@bracketed
      return missing_note_alert unless page

      copied = copied_lines(body_lines(page), @anchor)
      return Problem.alert("Can't find #{@anchor} in #{@name}") unless copied

      trimmed(copied.map { it.sub(BLOCK_ID, '') }).join("\n")
    end

    def render(metadata: NoMetadata)
      Raindown.commonmark(rewrite(metadata:))
    end

    private

    def missing_note_alert
      return Problem.alert('Needs a link to a note like [[Meeting notes#^decisions]]') unless @name

      Problem.alert("Can't find the note #{@name}")
    end

    def body_lines(page)
      FrontMatter.parse(Utils.read_markdown(page.file_path)).last.lines(chomp: true)
    end

    def copied_lines(lines, anchor)
      return lines unless anchor
      return block_lines(lines, anchor.delete_prefix('^')) if anchor.start_with?('^')

      section_lines(lines, anchor)
    end

    # The lines of the block whose ID is the given one: a list item with its children or else a paragraph or table.
    def block_lines(lines, id)
      index = prose_indexes(lines).find { lines[it][BLOCK_ID, 1] == id }
      return unless index

      headings = heading_lines(lines).map(&:first)
      return lines_above(lines, index - 1, headings) if lines[index].strip == "^#{id}"

      indent = lines[index][LIST_ITEM, 1]
      return list_item_lines(lines, index, indent) if indent

      lines_above(lines, index, headings)
    end

    def list_item_lines(lines, index, indent)
      last = index
      last += 1 while lines[last + 1]&.match?(/\A#{indent}[ \t]+\S/)
      lines[index..last]
    end

    # The lines up to and including the last one back to the blank line or heading above them.
    def lines_above(lines, last, headings)
      first = last
      first -= 1 while first.positive? && !lines[first - 1].strip.empty? && !headings.include?(first - 1)
      lines[first..last]
    end

    # The lines under the heading the anchor names by its text or its ID up to the next heading as high.
    def section_lines(lines, anchor)
      headings = heading_lines(lines)
      index, level = headings.find { |_, _, text| section_named?(text, anchor) }
      return unless index

      after = headings.find { |at, other, _| at > index && other <= level }
      lines[index + 1...(after&.first || lines.length)]
    end

    def section_named?(text, anchor)
      plain = MarkdownHeadings.plain(text)
      plain.casecmp?(anchor) || MarkdownHeadings.anchor(plain) == MarkdownHeadings.anchor(anchor)
    end

    # Each # heading outside fenced code as its line index and level and text.
    def heading_lines(lines)
      prose_indexes(lines).filter_map do |index|
        match = lines[index].match(MarkdownHeadings::ATX)
        [index, match[1].length, match[2].to_s] if match
      end
    end

    # The index of each line outside fenced code.
    def prose_indexes(lines)
      fence = nil
      lines.each_index.reject do |index|
        marker = lines[index][MarkdownHeadings::FENCE, 1]
        code = marker || fence
        fence = MarkdownHeadings.fence_after(fence, marker) if code
        code
      end
    end

    def trimmed(lines)
      lines.drop_while { it.strip.empty? }.reverse.drop_while { it.strip.empty? }.reverse
    end
  end
end
