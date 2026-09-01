require "rails_helper"

RSpec.describe Geocoding::Haversine do
  describe ".distance_km" do
    it "returns 0 for the same point" do
      expect(described_class.distance_km(-23.5505, -46.6333, -23.5505, -46.6333)).to eq(0.0)
    end

    it "returns approximately the known distance between two real coordinates" do
      # São Paulo to Rio de Janeiro city centers, real straight-line distance is ~360km
      distance = described_class.distance_km(-23.5505, -46.6333, -22.9068, -43.1729)
      expect(distance).to be_within(5).of(360)
    end

    it "returns approximately 111km for 1 degree of latitude" do
      distance = described_class.distance_km(0, 0, 1, 0)
      expect(distance).to be_within(1).of(111)
    end

    it "is nil-safe" do
      expect(described_class.distance_km(nil, -46.6333, -22.9068, -43.1729)).to eq(0.0)
      expect(described_class.distance_km(-23.5505, nil, -22.9068, -43.1729)).to eq(0.0)
      expect(described_class.distance_km(-23.5505, -46.6333, nil, -43.1729)).to eq(0.0)
      expect(described_class.distance_km(-23.5505, -46.6333, -22.9068, nil)).to eq(0.0)
    end
  end
end
