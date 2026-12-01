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

  describe 'matching records against an unloaded scope, a loaded scope and an Array of the same records' do

    def song_class(property, allowlist)
      Song.disposable_copy do
        assignable_values_for property do
          allowlist
        end
      end
    end

    shared_examples_for 'matching records by database row' do |form, expected_query_count|

      def to_form(relation, form)
        case form
        when :unloaded then relation
        when :loaded then relation.load
        when :array then relation.to_a
        end
      end

      let(:artist_song_class) { song_class(:artist, to_form(Artist.where(:signed => true), form)) }

      it 'accepts an allowed record' do
        artist_song_class.new(:artist => signed_artist).should be_valid
      end

      it 'accepts an instance of an ActiveType subclass for an allowed record' do
        artist_song_class.new(:artist => Artist::AsSigned.find(signed_artist.id)).should be_valid
        artist_song_class.new(:artist => ActiveType.cast(signed_artist, Artist::AsForm)).should be_valid
      end

      it 'rejects a plain record if the allowed records are of a subclass' do
        subclass_song_class = song_class(:artist, to_form(Artist::AsSigned.where(:signed => true), form))
        subclass_song_class.new(:artist => Artist::AsSigned.find(signed_artist.id)).should be_valid
        subclass_song_class.new(:artist => signed_artist).should_not be_valid
      end

      it 'rejects a forbidden record and an instance of an ActiveType subclass for it' do
        artist_song_class.new(:artist => unsigned_artist).should_not be_valid
        artist_song_class.new(:artist => Artist::AsSigned.find(unsigned_artist.id)).should_not be_valid
        artist_song_class.new(:artist => ActiveType.cast(unsigned_artist, Artist::AsForm)).should_not be_valid
      end

      it 'rejects a record of another table with the same id' do
        label = Label.create!(:id => signed_artist.id)
        promoter_song_class = song_class(:promoter, to_form(Artist.where(:signed => true), form))
        promoter_song_class.new(:promoter => signed_artist).should be_valid
        promoter_song_class.new(:promoter => label).should_not be_valid
      end

      it 'matches records with single table inheritance by their class' do
        indie_label = IndieLabel.create!
        major_label = MajorLabel.create!
        major_label_song_class = song_class(:label, to_form(MajorLabel.all, form))
        major_label_song_class.new(:label => major_label).should be_valid
        major_label_song_class.new(:label => indie_label).should_not be_valid
        label_song_class = song_class(:label, to_form(Label.all, form))
        label_song_class.new(:label => major_label).should be_valid
        label_song_class.new(:label => indie_label).should be_valid
      end

      it "needs #{expected_query_count} queries and instantiates no records to check a value" do
        klass = artist_song_class
        [[signed_artist, true], [unsigned_artist, false], [Artist::AsSigned.find(signed_artist.id), true]].each do |artist, valid|
          record = klass.new(:artist => artist)
          queries = nil
          class_names = instantiated_class_names do
            queries = sql_queries { record.valid?.should == valid }
          end
          queries.size.should == expected_query_count
          queries.each { |query| query.should =~ /\ASELECT 1 AS one\b/i }
          class_names.should == []
        end
      end

    end

    context 'with an unloaded scope' do
      it_should_behave_like 'matching records by database row', :unloaded, 1
    end

    context 'with a loaded scope' do
      it_should_behave_like 'matching records by database row', :loaded, 0
    end

    context 'with an Array of records' do
      it_should_behave_like 'matching records by database row', :array, 0
    end

  end

end
