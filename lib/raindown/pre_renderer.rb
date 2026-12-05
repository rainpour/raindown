# frozen_string_literal: true

require 'antlers'
require_relative 'edition'
require_relative 'bare_directives'
require_relative 'code'
require_relative 'code_blocks'
require_relative 'context'
require_relative 'front_matter'

module Raindown
  # Renders the directives whose output is Markdown, before Commonmarker reads it: variables, loops, conditions and lists.
  # So a loop's items become one Markdown list or table, and a heading's id and its entry in a table of contents
  # come from its text, like "# Notes for {name}" becoming "Notes for Mark" with the id "notes-for-mark".
  # Nodes bare or in comments, like toc: and list:, render before this. Nodes in <{ }> and endpoints render here, as
  # fragments of HTML that Raindown puts back once the document is HTML.
  module PreRenderer
    BLOCK_DIRECTIVES = %w[for if list].freeze
    # A for, if or list directive alone on its line, which leaves no line behind, so a loop's list items stay together.
    # A self-closing <{ :list folder: 'notes' }> isn't one, as only an open tag has props after its name.
    BLOCK_LINE = /^[ \t]*(<\{\s*(?:(?:#{BLOCK_DIRECTIVES.join('|')}):[^}]*|:(?:#{BLOCK_DIRECTIVES.join('|')})\s*)\}>)[ \t]*\n/
    # An endpoint's directive or end tag in a comment, which renders as it would in Antlers' delimiters.
    ENDPOINT_COMMENT = /\A( {0,3})<!--\s*(endpoint:.*?|:endpoint)\s*-->/

    module_function

    # A Markdown Component's template is given its slot, which only it can render with <{ :slot }>.
    def render(markdown, variables:, context: Context.new, slot: nil)
      markdown = BareDirectives.expand(markdown) if context.bare
      markdown = delimited_endpoints(markdown) if markdown.include?('<!--')
      return markdown unless markdown.include?('{')

      markdown = Code.hide_braces(markdown.dup.force_encoding('UTF-8'))
      body = FrontMatter.parse(markdown).last
      "#{markdown.delete_suffix(body)}#{render_body(body, variables, context, slot)}"
    end

    # The endpoints in comments in Antlers' delimiters, which the template pass renders, leaving code as it is.
    def delimited_endpoints(markdown)
      lines = markdown.lines
      index = 0

      while index < lines.length
        code = CodeBlocks.at(lines, index)
        lines[index] = lines[index].sub(ENDPOINT_COMMENT) { "#{::Regexp.last_match(1)}<{ #{::Regexp.last_match(2)} }>" } unless code
        index = code ? code[:close] + 1 : index + 1
      end

      lines.join
    end

    def render_body(body, variables, context, slot)
      template = body.gsub(BLOCK_LINE, '\1')
      return body unless template.include?('{')

      # Antlers strips the whitespace around a template, which can be Markdown, like an indented code block.
      leading = template[/\A\s*/]
      trailing = template[/\s*\z/]
      # Write-in nodes and endpoints, when the edition has them, render here too, where loop variables are in scope, and
      # keep their HTML as fragments.
      names = %i[html var if for]
      names << :yield if slot
      elements = Antlers::Elements[*names] + Raindown.edition.elements
      rendered = Antlers.render(ast: Antlers.ast(template:, elements:), current_binding: variables.binding, slot_node: slot, context:)

      "#{leading}#{rendered}#{trailing}"
    end
  end
end
