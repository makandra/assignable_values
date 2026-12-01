require 'spec_helper'

describe AssignableValues::ActiveRecord, 'with ActiveType' do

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

  context 'when the record is an instance of an ActiveType::Record subclass of the model' do

    let(:song_class) do
      Song.disposable_copy do
        assignable_values_for :artist do
          Artist.where(:signed => true)
        end
      end
    end

    let(:form_class_inheriting_restriction) do
      Class.new(ActiveType::Record[song_class]) do
        def self.name
          'Song::AsForm'
        end
      end
    end

    let(:form_class_declaring_restriction) do
      Class.new(ActiveType::Record[Song]) do
        def self.name
          'Song::AsForm'
        end

        assignable_values_for :artist do
          Artist.where(:signed => true)
        end
      end
    end

    [:form_class_inheriting_restriction, :form_class_declaring_restriction].each do |form_class_name|

      context "(#{form_class_name})" do

        let(:form_class) { send(form_class_name) }

        it 'validates the association' do
          form_class.new(:artist => signed_artist).should be_valid
          form_class.new(:artist => unsigned_artist).should_not be_valid
          form_class.new(:artist_id => unsigned_artist.id).should_not be_valid
        end

        it 'does not query the database for an unchanged foreign key on a saved form' do
          Song.disposable_copy.create!(:artist => unsigned_artist)
          form = form_class.find(Song.last.id)
          form.year = 1975 # change any other attribute to make the record dirty
          queries = sql_queries { form.valid?.should == true }
          queries.size.should == 0
        end

        it 'validates a changed foreign key on a saved form' do
          form = form_class.find(form_class.create!(:artist => signed_artist).id)
          form.artist_id = unsigned_artist.id
          form.should_not be_valid
          form.artist = signed_artist
          form.should be_valid
        end

      end

    end

  end

  context 'when the associated record is an instance of an ActiveType::Record subclass of the target model' do

    let(:song_class) do
      Song.disposable_copy do
        assignable_values_for :artist, :allow_blank => true do
          Artist.where(:signed => true)
        end

        assignable_values_for :promoter, :allow_blank => true do
          Artist.where(:signed => true)
        end
      end
    end

    it 'validates an instance of the subclass' do
      song_class.new(:artist => Artist::AsSigned.find(signed_artist.id)).should be_valid
      song_class.new(:artist => Artist::AsSigned.find(unsigned_artist.id)).should_not be_valid
    end

    it 'validates a record that was cast to the subclass' do
      song_class.new(:artist => ActiveType.cast(signed_artist, Artist::AsForm)).should be_valid
      song_class.new(:artist => ActiveType.cast(unsigned_artist, Artist::AsForm)).should_not be_valid
    end

    it 'stores the base class name as the type of a polymorphic association and validates it' do
      record = song_class.new(:promoter => Artist::AsForm.find(signed_artist.id))
      record.promoter_type.should == 'Artist'
      record.should be_valid
      record = song_class.new(:promoter => ActiveType.cast(unsigned_artist, Artist::AsForm))
      record.promoter_type.should == 'Artist'
      record.should_not be_valid
    end

  end

end
