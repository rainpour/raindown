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

  it 'escapes percent signs in link destinations without changing the displayed filename' do
    FileUtils.mkdir_p(File.join(@dir, 'Goals'))
    File.write(File.join(@dir, 'Goals', 'Progress 50%.md'), '')
    File.write(File.join(@dir, 'Goals', 'Weekly plan.md'), '')

    output = rewritten("List: folder: Goals\n")
    expect(output).to eq(<<~MARKDOWN)
      List: folder: Goals
      - [Progress 50%](<Goals/Progress 50%25.md>)
      - [Weekly plan](<Goals/Weekly plan.md>)
    MARKDOWN
    expect(rewritten(output)).to eq(output)
  end

  it 'escapes each literal percent sign in folders and filenames, even in %20' do
    FileUtils.mkdir_p(File.join(@dir, '100%'))
    File.write(File.join(@dir, '100%', '%%20.md'), "---\ntitle: 50% done\ntags: [goals]\n---\n")

    expect(rewritten("List: tags: goals\n")).to eq("List: tags: goals\n- [50% done](100%25/%25%2520.md)\n")
  end

  it 'leaves prose starting with List: as it is when it has no tags' do
    prose = "List:\n- milk\n- eggs\n\nList: milk and eggs\n- bread\n"

    expect(rewritten(prose)).to eq(prose)
  end

  it "leaves list: alone, which is Raindown's and needs bare directives" do
    expect(rewritten("list: folder: projects\n")).to eq("list: folder: projects\n")
  end
end
