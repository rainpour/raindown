# frozen_string_literal: true

require 'raindown'
require 'raindown/editing'
require 'tmpdir'

RSpec.describe Raindown::Block do
  around do |example|
    Raindown.edition = Raindown::Edition::BLOCKS
    Dir.mktmpdir do |dir|
      @dir = dir
      File.write(File.join(dir, 'Meeting notes.md'), <<~MARKDOWN)
        ---
        date: 2026-12-06
        ---

        # Meeting notes

        We met on Friday.
        It went well. ^summary

        ## Decisions

        - Ship v2 on Friday ^ship
          - Tell support first
        - Drop the legacy importer

        | Owner | Task |
        | ----- | ---- |
        | Sam   | Docs |

        ^owners

        ## Next
        Book a room. ^room
      MARKDOWN
      example.run
    end
  ensure
    Raindown.edition = nil
  end

  def rewritten(markdown)
    Raindown::Editing.rewrite_markdown(markdown, path: File.join(@dir, 'note.md'))[:output]
  end

  it 'copies a paragraph by its block ID without the ID' do
    expect(rewritten("Block: [[Meeting notes#^summary]]\n"))
      .to eq("Block: [[Meeting notes#^summary]]\nWe met on Friday.\nIt went well.\n")
  end

  it 'copies a list item with its children' do
    expect(rewritten("Block: [[Meeting notes#^ship]]\n"))
      .to eq("Block: [[Meeting notes#^ship]]\n- Ship v2 on Friday\n  - Tell support first\n")
  end

  it 'copies a table whose ID is on the line after it' do
    expect(rewritten("Block: [[Meeting notes#^owners]]\n"))
      .to eq("Block: [[Meeting notes#^owners]]\n| Owner | Task |\n| ----- | ---- |\n| Sam   | Docs |\n")
  end

  it 'stops a block at the heading straight above it' do
    expect(rewritten("Block: [[Meeting notes#^room]]\n")).to eq("Block: [[Meeting notes#^room]]\nBook a room.\n")
  end

  it 'leaves out an ID in fenced code and keeps a heading-like line in code that has an ID after it' do
    File.write(File.join(@dir, 'Setup.md'), "```md\nShip it ^ship\n```\n\nShip v2 ^ship\n\n```sh\n# install\nnpm i\n```\n^install\n")

    expect(rewritten("Block: [[Setup#^ship]]\n")).to eq("Block: [[Setup#^ship]]\nShip v2\n")
    expect(rewritten("Block: [[Setup#^install]]\n")).to eq("Block: [[Setup#^install]]\n```sh\n# install\nnpm i\n```\n")
  end

  it 'copies a section under its heading in comments when it has blank lines' do
    expect(rewritten("<!-- Block: [[meeting notes#decisions]] -->\n<!-- :Block -->\n")).to eq(<<~MARKDOWN)
      <!-- Block: [[meeting notes#decisions]] -->
      - Ship v2 on Friday
        - Tell support first
      - Drop the legacy importer

      | Owner | Task |
      | ----- | ---- |
      | Sam   | Docs |
      <!-- :Block -->
    MARKDOWN
  end

  it 'copies again when the source changes' do
    rewritten("Block: [[Meeting notes#Next]]\n")
    File.write(File.join(@dir, 'Meeting notes.md'), "## Next\nBook a bigger room.\n")

    expect(rewritten("Block: [[Meeting notes#Next]]\nBook a room.\n")).to eq("Block: [[Meeting notes#Next]]\nBook a bigger room.\n")
  end

  it "warns when the note or the block can't be found" do
    expect(rewritten("Block: [[Nowhere]]\n")).to include("> Can't find the note Nowhere")
    expect(rewritten("Block: [[Meeting notes#^gone]]\n")).to include("> Can't find ^gone in Meeting notes")
  end

  it 'copies by a link without its brackets' do
    expect(rewritten("Block: Meeting notes#^ship\n")).to eq("Block: Meeting notes#^ship\n- Ship v2 on Friday\n  - Tell support first\n")
  end

  it 'leaves prose starting with Block: as it is when it names no note and has no brackets' do
    prose = "Block: 9 to 11\n- focus time\n\nBlock: focus time: 2pm\n- deep work\n\nBlock:\n- a list\n"

    expect(rewritten(prose)).to eq(prose)
  end

  it 'leaves other capitalized words alone' do
    expect(rewritten("Note: call Sam\n")).to eq("Note: call Sam\n")
  end
end
