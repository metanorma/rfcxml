# frozen_string_literal: true

require "spec_helper"

RSpec.describe Rfcxml::V3::Reference do
  it "renders no quoteTitle where the source stated none" do
    xml = '<reference anchor="RFC2119" target="https://example.org/info/rfc2119"></reference>'
    reference = described_class.from_xml(xml)

    expect(reference.quote_title).to be_nil
    expect(reference.to_xml).not_to include("quoteTitle")
  end

  it "renders the quoteTitle the source stated" do
    xml = '<reference anchor="RFC2119" quoteTitle="false"></reference>'
    reference = described_class.from_xml(xml)

    expect(reference.quote_title).to eq("false")
    expect(reference.to_xml).to include('quoteTitle="false"')
  end
end
