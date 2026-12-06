# frozen_string_literal: true

require 'strscan'

module Raindown
  module Bases
    # A filter statement's text, strings, numbers, operators and names, as [kind, value] pairs.
    module Tokens
      TOKEN = /
        (?<string>"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')
        |(?<number>\d+(?:\.\d+)?)
        |(?<operator>==|!=|>=|<=|&&|\|\||[-+!<>(),.])
        |(?<name>[A-Za-z_]\w*)
      /x

      module_function

      # Nil when some of the text isn't any of them.
      def read(text)
        scanner = StringScanner.new(text)
        found = []
        while scanner.skip(/\s*/) && !scanner.eos?
          return unless scanner.scan(TOKEN)

          found << token(scanner)
        end
        found
      end

      def token(scanner)
        return [:value, scanner[:string][1..-2].gsub(/\\(.)/, '\\1')] if scanner[:string]
        return [:value, Integer(scanner[:number], exception: false) || Float(scanner[:number])] if scanner[:number]
        return [:operator, scanner[:operator]] if scanner[:operator]

        [:name, scanner[:name]]
      end
    end
  end
end
