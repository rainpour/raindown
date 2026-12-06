# frozen_string_literal: true

require 'raindown'
require 'raindown/editing'
require 'tmpdir'

RSpec.describe 'List: [[Books.base]]' do
  around do |example|
    Raindown.edition = Raindown::Edition::LISTS
    Dir.mktmpdir do |dir|
      @dir = dir
      write('Books/Dune.md', "---\nstatus: reading\nrating: 4\nauthor: Frank Herbert\n---\n#book #scifi/classic\n")
      write('Books/Piranesi.md', "---\nstatus: done\nrating: 5\nauthor: Susanna Clarke\n---\n#book links to [[Dune]]\n")
      write('Books/Drafts/Notes.md', "---\nstatus: reading\n---\n#book #draft\n")
      write('Recipes/Bread.md', "---\nrating: 3\n---\n#recipe\n")
      write('Books.base', <<~YAML)
        filters:
          and:
            - file.inFolder("Books")
            - file.hasTag("book")
            - not:
                - file.hasTag("draft")
        properties:
          note.author:
            displayName: Writer
        views:
          - type: table
            name: All books
            order:
              - file.name
              - note.author
              - rating
              - formula.stars
            sort:
              - property: rating
                direction: DESC
          - type: list
            name: Reading
            filters:
              and:
                - 'status == "reading"'
          - type: table
            name: Top
            limit: 1
            filters: "rating >= 4"
            sort:
              - property: rating
                direction: DESC
      YAML
      example.run
    end
  ensure
    Raindown.edition = nil
    Raindown::FileTimes.instance_variable_get(:@given).clear
  end

  def write(path, content)
    FileUtils.mkdir_p(File.dirname(File.join(@dir, path)))
    File.write(File.join(@dir, path), content)
  end

  def rewritten(markdown)
    Raindown::Editing.rewrite_markdown(markdown, path: File.join(@dir, 'index.md'))[:output]
  end

  it "writes out the first view as a table of its columns, sorted, without formulas, which it can't work out" do
    expect(rewritten("List: [[Books.base]]\n")).to eq(<<~MARKDOWN)
      List: [[Books.base]]
      | name | Writer | rating |
      | --- | --- | --- |
      | [Piranesi](Books/Piranesi.md) | Susanna Clarke | 5 |
      | [Dune](Books/Dune.md) | Frank Herbert | 4 |
    MARKDOWN
  end

  it 'writes out a view by its name with its own filters too as a list of links' do
    expect(rewritten("List: [[Books.base#Reading]]\n")).to eq("List: [[Books.base#Reading]]\n- [Dune](Books/Dune.md)\n")
  end

  it "keeps to a view's limit and leaves a link to a note alone" do
    expect(rewritten("List: [[Books#Top]]\n")).to eq("List: [[Books#Top]]\n")
    expect(rewritten("List: [[Books.base#Top]]\n")).to eq("List: [[Books.base#Top]]\n- [Piranesi](Books/Piranesi.md)\n")
  end

  it 'matches links and nested tags and properties' do
    write('Links.base', <<~YAML)
      filters:
        or:
          - file.hasLink("Dune")
          - file.hasTag("scifi")
          - and:
              - file.hasProperty("rating")
              - "rating < 4"
      views:
        - type: list
    YAML

    expect(rewritten("List: [[Links.base]]\n"))
      .to eq("List: [[Links.base]]\n- [Dune](Books/Dune.md)\n- [Piranesi](Books/Piranesi.md)\n- [Bread](Recipes/Bread.md)\n")
  end

  it 'reads dates and durations and the times Obsidian gave its files' do
    write('Books/Klara.md', "---\npublished: 2021-03-02\n---\n#book\n")
    write('Books/Piranesi.md', "---\npublished: 2020-09-15\n---\n#book\n")
    write('Books/Dune.md', "---\npublished: 1965-08-01\n---\n#book\n")
    days_ago = ->(days) { ((Time.now - (days * 86_400)).to_f * 1000).round }
    times = { 'Klara' => 30, 'Piranesi' => 2, 'Dune' => 1 }
            .to_h { |name, days| [File.join(@dir, "Books/#{name}.md"), [days_ago[400], days_ago[days]]] }
    Raindown::FileTimes.give(times)
    Raindown::FileTimes.give(File.join(@dir, 'Books/Dune.md') => [nil, days_ago[1]], File.join(@dir, 'Recipes/Bread.md') => [nil, nil])
    write('Recent.base', <<~YAML)
      filters:
        and:
          - 'published >= date("2000-01-01") && published < today() + "1 day"'
          - file.mtime > now() - "1 week"
          - file.ctime < now() - "1 year"
      views:
        - type: table
          order: [file.name, published]
          sort:
            - property: file.mtime
              direction: ASC
    YAML

    expect(rewritten("List: [[Recent.base]]\n"))
      .to eq("List: [[Recent.base]]\n| name | published |\n| --- | --- |\n| [Piranesi](Books/Piranesi.md) | 2020-09-15 |\n")
  end

  it 'reads methods on values and the top folder' do
    write('Top.md', "# Top\n")
    write('Methods.base', <<~YAML)
      filters:
        or:
          - file.path.contains("Recipes/")
          - file.name.endsWith("une.md")
          - file.tags.containsAny("#draft", "nothing")
          - file.folder == "/"
      views:
        - type: list
          filters: '!file.hasTag("recipe") || file.basename.lower() == "bread"'
    YAML

    expect(rewritten("List: [[Methods.base]]\n")).to eq(<<~MARKDOWN)
      List: [[Methods.base]]
      - [Notes](Books/Drafts/Notes.md)
      - [Dune](Books/Dune.md)
      - [Bread](Recipes/Bread.md)
      - [Top](Top.md)
    MARKDOWN
  end

  it "says when it can't find the base or the view or read a filter" do
    write('Formula.base', "filters: 'formula.ppu > 5'\n")
    write('Replace.base', "filters: 'file.name.replace(\"a\", \"b\") == \"b\"'\n")

    expect(rewritten("List: [[Nowhere.base]]\n")).to include("> Can't find the base Nowhere.base")
    expect(rewritten("List: [[Books.base#Gone]]\n")).to include("> Can't find the view Gone in Books.base")
    expect(rewritten("List: [[Formula.base]]\n")).to include("> Can't read formula.ppu > 5 in a base's filters yet")
    expect(rewritten("List: [[Replace.base]]\n")).to include(%(> Can't read file.name.replace("a", "b") == "b" in a base's filters yet))
  end
end
