# frozen_string_literal: true

require 'raindown'
require 'raindown/editing'
require 'tmpdir'

RSpec.describe Raindown::NoteList do
  around do |example|
    Raindown.edition = Raindown::Edition::LISTS
    Dir.mktmpdir do |dir|
      @dir = dir
      FileUtils.mkdir_p(File.join(dir, 'projects'))
      File.write(File.join(dir, 'projects', 'Website.md'), "---\ntags: [work]\n---\n# Website\n")
      File.write(File.join(dir, 'projects', 'Garden.md'), "# Garden\n\nPlanting #outdoors\n")
      example.run
    end
  ensure
    Raindown.edition = nil
  end

  def rewritten(markdown)
    Raindown::Editing.rewrite_markdown(markdown, path: File.join(@dir, 'index.md'))[:output]
  end

  it 'lists the notes in a folder or with a tag in any note' do
    expect(rewritten("List: folder: projects\n"))
      .to eq("List: folder: projects\n- [Garden](projects/Garden.md)\n- [Website](projects/Website.md)\n")
    expect(rewritten("List: tags: work\n")).to eq("List: tags: work\n- [Website](projects/Website.md)\n")
    expect(rewritten("List: tags: outdoors\n")).to eq("List: tags: outdoors\n- [Garden](projects/Garden.md)\n")
  end

  it 'leaves prose starting with List: as it is when it has no tags' do
    prose = "List:\n- milk\n- eggs\n\nList: milk and eggs\n- bread\n"

    expect(rewritten(prose)).to eq(prose)
  end

  it "leaves list: alone, which is Raindown's and needs bare directives" do
    expect(rewritten("list: folder: projects\n")).to eq("list: folder: projects\n")
  end
end
