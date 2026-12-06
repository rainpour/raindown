# frozen_string_literal: true

require_relative '../code'

module Raindown
  # A note's tags as Obsidian finds them: in its front matter and as #tags in its text, with a nested tag like
  # #reading/next also in reading.
  module NoteTags
    # A tag has a letter or _ or - or / so #1 isn't one and it can't follow a word or a link's ]( like page#part does.
    INLINE = %r{(?<![\w#&/])(?<!\]\()#([\p{L}\p{N}_/-]*[\p{L}_/-][\p{L}\p{N}_/-]*)}

    module_function

    # The front matter with the #tags in the note's text among its tags.
    def with_inline(front_matter, body)
      inline = inline(body)
      return front_matter if inline.empty?

      front_matter.merge(tags: [*Array(front_matter[:tags]), *inline].uniq)
    end

    # The #tags in the text outside its code and link destinations.
    def inline(markdown)
      code = Code.ranges(markdown)
      found = []
      markdown.scan(INLINE) do
        match = ::Regexp.last_match
        found << match[1] if code.none? { it.cover?(match.byteoffset(0)[0]) }
      end
      found.uniq
    end

    # The tags nested tags are in like reading for reading/next.
    def parents(tags)
      Array(tags).flat_map do |tag|
        parts = tag.to_s.split('/')
        (1...parts.length).map { parts.first(it).join('/') }
      end
    end
  end
end
