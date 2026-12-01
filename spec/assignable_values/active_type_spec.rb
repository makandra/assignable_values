require 'spec_helper'

describe AssignableValues::ActiveRecord, 'with ActiveType' do

  before do
    skip 'active_type is not in the bundle' unless defined?(ActiveType)
  end

  let!(:signed_artist) { Artist.create!(:signed => true) }
  let!(:unsigned_artist) { Artist.create!(:signed => false) }

  context 'with a virtual foreign key on an ActiveType::Record' do

    let(:form_class) do
      Class.new(ActiveType::Record[Song]) do
        def self.name
          'Song::AsTransferForm'
        end

        attribute :target_artist_id, :integer
        belongs_to :target_artist, :class_name => 'Artist'

        assignable_values_for :target_artist, :allow_blank => true do
          Artist.where(:signed => true)
        end
      end
    end

    let(:form) { form_class.find(Song.create!.id) }

    it 'validates a foreign key that is changed on a saved record' do
      form.should be_valid
      form.target_artist_id = unsigned_artist.id
      form.should_not be_valid
      form.target_artist_id = Artist.maximum(:id) + 1
      form.should_not be_valid
      form.target_artist_id = signed_artist.id
      form.should be_valid
    end

    it 'validates a record that is assigned on a saved record' do
      form.target_artist = unsigned_artist
      form.should_not be_valid
      form.target_artist = signed_artist
      form.should be_valid
    end

  end

  context 'with an ActiveType::Object' do

    let(:transfer_class) do
      Class.new(ActiveType::Object) do
        def self.name
          'Transfer'
        end

        attribute :artist_id, :integer
        belongs_to :artist

        assignable_values_for :artist do
          Artist.where(:signed => true)
        end
      end
    end

    it 'validates the foreign key again after the object was saved' do
      transfer = transfer_class.new(:artist => signed_artist)
      transfer.save.should == true
      transfer.should be_valid
      transfer.artist_id = unsigned_artist.id
      transfer.should_not be_valid
      transfer.artist = unsigned_artist
      transfer.should_not be_valid
    end

  end

end
