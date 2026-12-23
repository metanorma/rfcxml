# frozen_string_literal: true

require "spec_helper"
require "open3"
require "rbconfig"

# Ractor contract (rfcxml#54): metanorma compiles documents in non-main
# Ractors, so the public API has to run there.
#
# Every example runs in a child Ruby process: once a process has spawned a
# Ractor, later examples in it can fail on lazy class-level state, so the
# suite process never creates one.
RSpec.describe "Ractor conformance" do
  # Runs the block inside Ractor.new in a fresh process and returns its
  # printed result. Ractor#take became Ractor#value in Ruby 4.0.
  def in_child_ractor(args, body)
    script = +"require \"rfcxml\"\n"
    script << "ractor = Ractor.new(#{args.inspect}) { |*a| #{body} }\n"
    result = "RUBY_VERSION.start_with?('3.') ? ractor.take : ractor.value"
    script << "print(#{result})\n"

    out, err, status = Open3.capture3(RbConfig.ruby, "-Ilib", "-e", script)
    raise "#{err}#{out}" unless status.success?

    out
  end

  let(:rfc_xml) do
    <<~XML
      <?xml version="1.0" encoding="utf-8"?>
      <rfc version="3" docName="draft-example-test-00" category="info"
           ipr="trust200902">
        <front>
          <title abbrev="Example">Example RFC</title>
          <author fullname="Jane Doe" surname="Doe" initials="J.">
            <address>
              <email>jane@example.com</email>
            </address>
          </author>
          <date year="2025" month="January"/>
          <abstract>
            <t>An example abstract.</t>
          </abstract>
        </front>
        <middle>
          <section anchor="intro">
            <name>Introduction</name>
            <t>Hello world.</t>
          </section>
        </middle>
      </rfc>
    XML
  end

  let(:rfc_index_xml) do
    <<~XML
      <?xml version="1.0" encoding="utf-8"?>
      <rfc-index xmlns="https://www.rfc-editor.org/rfc-index">
        <rfc-entry>
          <doc-id>RFC1</doc-id>
          <title>Host Software</title>
          <author><name>S. Crocker</name></author>
          <date><month>April</month><year>1969</year></date>
          <format><file-format>TXT</file-format></format>
          <current-status>UNKNOWN</current-status>
          <publication-status>UNKNOWN</publication-status>
          <stream>Legacy</stream>
          <doi>10.17487/RFC0001</doi>
        </rfc-entry>
      </rfc-index>
    XML
  end

  it "parses an RFC XML document in a non-main Ractor" do
    result = in_child_ractor(
      rfc_xml,
      "rfc = Rfcxml::V3::Rfc.from_xml(a[0]); " \
      "[rfc.doc_name, rfc.category, rfc.front.title.content, " \
      "rfc.middle.section.first.name.content, " \
      "rfc.middle.section.first.t.first.content].inspect",
    )

    expect(result).to eq(
      '["draft-example-test-00", "info", "Example RFC", ' \
      '["Introduction"], ["Hello world."]]',
    )
  end

  it "creates and serializes an RFC XML document in a non-main Ractor" do
    result = in_child_ractor(
      nil,
      "rfc = Rfcxml::V3::Rfc.new(" \
      "number: '9999', category: 'info', submission_type: 'IETF', " \
      "ipr: 'trust200902', version: '3', " \
      "front: Rfcxml::V3::Front.new(" \
      "title: Rfcxml::V3::Title.new(content: 'A Test RFC'), " \
      "author: [Rfcxml::V3::Author.new(fullname: 'Jane Doe')], " \
      "date: Rfcxml::V3::Date.new(year: '2025')), " \
      "middle: Rfcxml::V3::Middle.new(section: [" \
      "Rfcxml::V3::Section.new(anchor: 'overview', " \
      "name: Rfcxml::V3::Name.new(content: ['Overview']), " \
      "t: [Rfcxml::V3::Text.new(content: ['Hello world.'])] )])); " \
      "xml = rfc.to_xml(pretty: true, declaration: true, " \
      "encoding: 'utf-8'); " \
      "reparsed = Rfcxml::V3::Rfc.from_xml(xml); " \
      "[xml.include?('number=\"9999\"'), xml.include?('A Test RFC'), " \
      "reparsed.number, reparsed.front.title.content, " \
      "reparsed.middle.section.first.name.content, " \
      "reparsed.middle.section.first.t.first.content].inspect",
    )

    expect(result).to eq(
      '[true, true, "9999", "A Test RFC", ["Overview"], ' \
      '["Hello world."]]',
    )
  end

  it "parses an RFC index in a non-main Ractor" do
    result = in_child_ractor(
      rfc_index_xml,
      "index = Rfcxml::RfcIndex::RfcIndex.from_xml(a[0]); " \
      "entry = index.rfc_entry.first; " \
      "[index.rfc_entry.size, entry.doc_id, entry.title, " \
      "entry.doi].inspect",
    )

    expect(result).to eq('[1, "RFC1", "Host Software", "10.17487/RFC0001"]')
  end
end
