require 'spec_helper'

def save_without_validation(record)
  if ActiveRecord::VERSION::MAJOR < 3
    record.save(false)
  else
    record.save(:validate => false)
  end
end

describe AssignableValues::ActiveRecord do

  describe '.assignable_values' do

    it 'should raise an error when not called with a block or :through option' do
      expect do
        Song.disposable_copy do
          assignable_values_for :genre
        end
      end.to raise_error(AssignableValues::NoValuesGiven)
    end

    it 'should raise an error when called with unsupported options' do
      expect do
        Song.disposable_copy do
          assignable_values_for :genre, unsupported_option: 42
        end
      end.to raise_error(AssignableValues::UnsupportedOption, 'The following options are not supported: :unsupported_option')
    end

    context 'when validating virtual attributes' do

      before :each do
        @klass = Song.disposable_copy do
          assignable_values_for :virtual_sub_genre do
            %w[pop rock]
          end

          assignable_values_for :virtual_multi_genres, :multiple => true, :allow_blank => true do
            %w[pop rock]
          end
        end
      end

      it 'should validate that the attribute is allowed' do
        @klass.new(:virtual_sub_genre => 'pop').should be_valid
        @klass.new(:virtual_sub_genre => 'disallowed value').should_not be_valid
      end

      it 'should not allow nil for the attribute value' do
        @klass.new(:virtual_sub_genre => nil).should_not be_valid
      end

      it 'should generate a method returning the humanized value' do
        song = @klass.new(:virtual_sub_genre => 'pop')
        song.humanized_virtual_sub_genre.should == 'Pop music'
        song.humanized_virtual_sub_genre('rock').should == 'Rock music'
        song.humanized_virtual_multi_genre('rock').should == 'Rock music'
      end

    end

    context 'when the options are passed as a hash' do
      before :each do
        @klass = Song.disposable_copy do
          assignable_values_for(:virtual_multi_genres, { :multiple => true, :allow_blank => true }) do
            %w[pop rock]
          end
        end
      end

      it 'should not raise an error' do
        @klass.new(:virtual_multi_genres => ['rock']).should be_valid
      end
    end

    context 'when validating virtual attributes with multiple: true' do

      context 'with allow_blank: false' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :virtual_multi_genres, :multiple => true do
              %w[pop rock]
            end
          end
        end

        it 'should validate that the attribute is a subset' do
          @klass.new(:virtual_multi_genres => ['pop']).should be_valid
          @klass.new(:virtual_multi_genres => ['pop', 'rock']).should be_valid
          @klass.new(:virtual_multi_genres => ['pop', 'disallowed value']).should_not be_valid
        end

        it 'should not allow nil or [] for allow_blank: false' do
          @klass.new(:virtual_multi_genres => nil).should_not be_valid
          @klass.new(:virtual_multi_genres => []).should_not be_valid
        end

      end

      context 'with allow_blank: true' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :virtual_multi_genres, :multiple => true, :allow_blank => true do
              %w[pop rock]
            end
          end
        end

        it 'should allow nil or [] for allow_blank: false' do
          @klass.new(:virtual_multi_genres => nil).should be_valid
          @klass.new(:virtual_multi_genres => []).should be_valid
        end

      end

    end

    context 'when validating scalar attributes' do

      context 'without options' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :genre do
              %w[pop rock]
            end

            assignable_values_for :virtual_multi_genres, :multiple => true, :allow_blank => true do
              %w[pop rock]
            end
          end
        end

        it 'should validate that the attribute is allowed' do
          @klass.new(:genre => 'pop').should be_valid
          @klass.new(:genre => 'disallowed value').should_not be_valid
        end

        it 'should use the same error message as validates_inclusion_of' do
          record = @klass.new(:genre => 'disallowed value')
          record.valid?
          errors = record.errors[:genre]
          error = errors.respond_to?(:first) ? errors.first : errors # the return value sometimes was a string, sometimes an Array in Rails
          error.should == I18n.t('errors.messages.inclusion')
        end

        it 'should not allow nil for the attribute value' do
          @klass.new(:genre => nil).should_not be_valid
        end

        it 'should allow a previously saved value even if that value is no longer allowed' do
          record = @klass.create!(:genre => 'pop')
          @klass.update_all(:genre => 'pretend previously valid value') # update without validations for the sake of this test
          record.reload.should be_valid
        end

        it 'should allow a previously saved, blank value even if that value is no longer allowed' do
          record = @klass.create!(:genre => 'pop')
          @klass.update_all(:genre => '') # update without validations for the sake of this test
          record.reload.should be_valid
        end

        it 'should not allow nil (the "previous value") if the record was never saved' do
          record = @klass.new(:genre => nil)
          # Show that nil is not assignable, even though `record.genre_was` is nil.
          record.should_not be_valid
        end

        it 'should generate a method returning the humanized value' do
          song = @klass.new(:genre => 'pop')
          song.humanized_genre.should == 'Pop music'
        end

        it 'should generate a method returning the humanized value, which is nil when the value is blank' do
          song = @klass.new
          song.genre = nil
          song.humanized_genre.should be_nil
          song.genre = ''
          song.humanized_genre.should be_nil
        end

        it 'should generate an instance method to retrieve the humanization of any given value' do
          song = @klass.new(:genre => 'pop')
          song.humanized_genre('rock').should == 'Rock music'
        end

        it 'should generate a class method to retrieve the humanization of any given value' do
          @klass.humanized_genre('rock').should == 'Rock music'
        end

        context 'for multiple: true' do
          it 'should raise when trying to humanize a value without an argument' do
            song = @klass.new
            proc { song.humanized_virtual_multi_genre }.should raise_error(ArgumentError)
          end

          it 'should generate an instance method to retrieve the humanization of any given value' do
            song = @klass.new(:genre => 'pop')
            song.humanized_virtual_multi_genre('rock').should == 'Rock music'
          end

          it 'should generate a class method to retrieve the humanization of any given value' do
            @klass.humanized_virtual_multi_genre('rock').should == 'Rock music'
          end

          it 'should generate an instance method to retrieve the humanizations of all current values' do
            song = @klass.new
            song.virtual_multi_genres = nil
            song.humanized_virtual_multi_genres.should == nil
            song.virtual_multi_genres = []
            song.humanized_virtual_multi_genres.should == []
            song.virtual_multi_genres = ['pop', 'rock']
            song.humanized_virtual_multi_genres.should == ['Pop music', 'Rock music']
          end
        end
      end

      context 'if the :allow_blank option is set to true' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :genre, :allow_blank => true do
              %w[pop rock]
            end
          end
        end

        it 'should allow nil for the attribute value' do
          @klass.new(:genre => nil).should be_valid
        end

        it 'should allow an empty string as value' do
          @klass.new(:genre => '').should be_valid
        end

      end

      context 'if the :allow_blank option is set to a symbol that refers to an instance method' do

        before :each do
          @klass = Song.disposable_copy do

            attr_accessor :genre_may_be_blank

            assignable_values_for :genre, :allow_blank => :genre_may_be_blank do
              %w[pop rock]
            end

          end
        end

        it 'should call that method to determine if a blank value is allowed' do
          @klass.new(:genre => '', :genre_may_be_blank => true).should be_valid
          @klass.new(:genre => '', :genre_may_be_blank => false).should_not be_valid
        end

      end

      context 'if the :allow_blank option is set to a lambda' do

        before :each do
          @klass = Song.disposable_copy do

            attr_accessor :genre_may_be_blank

            assignable_values_for :genre, :allow_blank => lambda { genre_may_be_blank } do
              %w[pop rock]
            end

          end
        end

        it 'should evaluate that lambda in the record context to determine if a blank value is allowed' do
          @klass.new(:genre => '', :genre_may_be_blank => true).should be_valid
          @klass.new(:genre => '', :genre_may_be_blank => false).should_not be_valid
        end

      end

      context 'if the :message option is set to a string' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :genre, :message => 'should be something different' do
              %w[pop rock]
            end
          end
        end

        it 'should use this string as a custom error message' do
          record = @klass.new(:genre => 'disallowed value')
          record.valid?
          errors = record.errors[:genre]
          error = errors.respond_to?(:first) ? errors.first : errors # the return value sometimes was a string, sometimes an Array in Rails
          error.should == 'should be something different'
        end

      end

    end

    context 'when validating scalar attributes with multiple: true' do

      context 'without options' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :multi_genres, :multiple => true do
              %w[pop rock]
            end
          end
        end

        it 'should validate that the attribute is allowed' do
          @klass.new(:multi_genres => ['pop']).should be_valid
          @klass.new(:multi_genres => ['pop', 'rock']).should be_valid
          @klass.new(:multi_genres => ['pop', 'invalid value']).should_not be_valid
        end

        it 'should not allow a scalar attribute' do
          @klass.new(:multi_genres => 'pop').should_not be_valid
        end

        it 'should not allow nil or [] for the attribute value' do
          @klass.new(:multi_genres => nil).should_not be_valid
          @klass.new(:multi_genres => []).should_not be_valid
        end

        it 'should allow a subset of previously saved values even if that value is no longer allowed' do
          record = @klass.create!(:multi_genres => ['pop'])
          record.multi_genres = ['pretend', 'previously', 'valid', 'value']
          save_without_validation(record) # update without validation for the sake of this test
          record.reload.should be_valid
          record.multi_genres = ['valid', 'previously', 'pop']
          record.should be_valid
        end

        it 'should allow a previously saved, blank value even if that value is no longer allowed' do
          record = @klass.create!(:multi_genres => ['pop'])
          @klass.update_all(:multi_genres => []) # update without validations for the sake of this test
          record.reload.should be_valid
        end

      end

      context 'if the :allow_blank option is set to true' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :multi_genres, :multiple => true, :allow_blank => true do
              %w[pop rock]
            end
          end
        end

        it 'should allow nil for the attribute value' do
          @klass.new(:multi_genres => nil).should be_valid
        end

        it 'should allow an empty array as value' do
          @klass.new(:multi_genres => []).should be_valid
        end

      end

    end

    context 'when validating scalar attributes from a store_accessor' do

      context 'without options' do

        before :each do
          @klass = Song.disposable_copy do
            store :metadata, accessors: [:format], coder: JSON

            assignable_values_for :format do
              %w[mp3 wav]
            end
          end
        end

        it 'should validate that the attribute is allowed' do
          @klass.new(:format => 'mp3').should be_valid
          @klass.new(:format => 'disallowed value').should_not be_valid
        end

        it 'should use the same error message as validates_inclusion_of' do
          record = @klass.new(:format => 'disallowed value')
          record.valid?
          errors = record.errors[:format]
          error = errors.respond_to?(:first) ? errors.first : errors # the return value sometimes was a string, sometimes an Array in Rails
          error.should == I18n.t('errors.messages.inclusion')
        end

        it 'should not allow nil for the attribute value' do
          @klass.new(:format => nil).should_not be_valid
        end

        it 'should allow a previously saved value even if that value is no longer allowed' do
          record = @klass.create!(:format => 'mp3')

          record.update_column(:metadata, { 'format' => 'pretend previously valid value' }) # update without validations for the sake of this test
          record.reload.should be_valid
        end

        it 'should allow a previously saved, blank format value even if that value is no longer allowed' do
          record = @klass.create!(:format => 'mp3')

          record.update_column(:metadata, { 'format' => nil }) # update without validations for the sake of this test
          record.reload.should be_valid
        end

        it 'should not allow nil (the "previous value") if the record was never saved' do
          record = @klass.new(:format => nil)
          record.should_not be_valid
        end

        it 'should generate a method returning the humanized value' do
          song = @klass.new(:format => 'mp3')
          song.humanized_format.should == 'MP3-Codec'
        end

        it 'should generate a method returning the humanized value, which is nil when the value is blank' do
          song = @klass.new
          song.format = nil
          song.humanized_format.should be_nil
          song.format = ''
          song.humanized_format.should be_nil
        end

        it 'should generate an instance method to retrieve the humanization of any given value' do
          song = @klass.new(:format => 'mp3')
          song.humanized_format('wav').should == 'WAV-Codec'
        end

        it 'should generate a class method to retrieve the humanization of any given value' do
          @klass.humanized_format('wav').should == 'WAV-Codec'
        end

        context 'for multiple: true' do
          before :each do
            @klass = Song.disposable_copy do
              store :metadata, accessors: [:instruments], coder: JSON

              assignable_values_for :instruments, multiple: true do
                %w[piano drums guitar]
              end
            end
          end

          it 'allows multiple assignments' do
            song = @klass.new(:instruments => %w[guitar drums])
            song.should be_valid
          end

          it 'should raise when trying to humanize a value without an argument' do
            song = @klass.new
            proc { song.humanized_instrument }.should raise_error(ArgumentError)
          end

          it 'should generate an instance method to retrieve the humanization of any given value' do
            song = @klass.new(:instruments => 'drums')
            song.humanized_instrument('piano').should == 'Piano'
          end

          it 'should generate a class method to retrieve the humanization of any given value' do
            @klass.humanized_instrument('piano').should == 'Piano'
          end

          it 'should generate an instance method to retrieve the humanizations of all current values' do
            song = @klass.new
            song.instruments = nil
            song.humanized_instruments.should == nil
            song.instruments = []
            song.humanized_instruments.should == []
            song.instruments = ['piano', 'drums']
            song.humanized_instruments.should == ['Piano', 'Drums']
          end
        end
      end

      context 'if the :allow_blank option is set to true' do

        before :each do
          @klass = Song.disposable_copy do

            store :metadata, accessors: [:format], coder: JSON

            assignable_values_for :format, :allow_blank => true do
              %w[mp3 wav]
            end
          end
        end

        it 'should allow nil for the attribute value' do
          @klass.new(:format => nil).should be_valid
        end

        it 'should allow an empty string as value' do
          @klass.new(:format => '').should be_valid
        end

      end

      context 'if the :allow_blank option is set to a symbol that refers to an instance method' do

        before :each do
          @klass = Song.disposable_copy do

            store :metadata, accessors: [:format], coder: JSON

            attr_accessor :format_may_be_blank

            assignable_values_for :format, :allow_blank => :format_may_be_blank do
              %w[mp3 wav]
            end

          end
        end

        it 'should call that method to determine if a blank value is allowed' do
          @klass.new(:format => '', :format_may_be_blank => true).should be_valid
          @klass.new(:format => '', :format_may_be_blank => false).should_not be_valid
        end

      end

      context 'if the :allow_blank option is set to a lambda' do

        before :each do
          @klass = Song.disposable_copy do

            store :metadata, accessors: [:format], coder: JSON

            attr_accessor :format_may_be_blank

            assignable_values_for :format, :allow_blank => lambda { format_may_be_blank } do
              %w[mp3 wav]
            end

          end
        end

        it 'should evaluate that lambda in the record context to determine if a blank value is allowed' do
          @klass.new(:format => '', :format_may_be_blank => true).should be_valid
          @klass.new(:format => '', :format_may_be_blank => false).should_not be_valid
        end

      end

      context 'if the :message option is set to a string' do

        before :each do
          @klass = Song.disposable_copy do

            store :metadata, accessors: [:format], coder: JSON

            assignable_values_for :format, :message => 'should be something different' do
              %w[mp3 wav]
            end
          end
        end

        it 'should use this string as a custom error message' do
          record = @klass.new(:format => 'disallowed value')
          record.valid?
          errors = record.errors[:format]
          error = errors.respond_to?(:first) ? errors.first : errors # the return value sometimes was a string, sometimes an Array in Rails
          error.should == 'should be something different'
        end

      end

    end

    context 'when validating belongs_to associations' do

      it 'should validate that the association is allowed' do
        allowed_association = Artist.create!
        disallowed_association = Artist.create!
        klass = Song.disposable_copy do
          assignable_values_for :artist do
            [allowed_association]
          end
        end
        klass.new(:artist => allowed_association).should be_valid
        klass.new(:artist => disallowed_association).should_not be_valid
      end

      it 'should attach errors to the foreign key of the association, not the association itself ' do
        allowed_association = Artist.create!
        disallowed_association = Artist.create!
        klass = Song.disposable_copy do
          assignable_values_for :artist do
            [allowed_association]
          end
        end
        record = klass.new(:artist => disallowed_association)
        record.valid?
        errors = record.errors[:artist_id]
        error = errors.respond_to?(:first) ? errors.first : errors # the return value sometimes was a string, sometimes an Array in Rails
        error.should == I18n.t('errors.messages.inclusion')
      end

      it 'uses the defined foreign key of the association' do
        klass = Song.disposable_copy do
          belongs_to :creator, :foreign_key => 'artist_id', :class_name => 'Artist'

          assignable_values_for :creator do
            []
          end
        end

        song = klass.new(:creator => Artist.new)
        song.valid?
        song.errors[:artist_id].should be_present
      end

      it 'should allow a nil association if the :allow_blank option is set' do
        klass = Song.disposable_copy do
          assignable_values_for :artist, :allow_blank => true do
            []
          end
        end
        record = klass.new
        record.artist.should be_nil
        record.should be_valid
      end

      it 'should allow a previously saved association, even if that association is no longer allowed' do
        allowed_association = Artist.create!
        disallowed_association = Artist.create!
        klass = Song.disposable_copy
        record = klass.create!(:artist => disallowed_association)
        klass.class_eval do
          assignable_values_for :artist do
            [allowed_association]
          end
        end
        record.should be_valid
      end

      it 'should not request the list of assignable values during validation if the association has not changed' do
        allowed_association = Artist.create!
        klass = Song.disposable_copy
        record = klass.create!(:artist => allowed_association)

        request_count = 0

        klass.class_eval do
          assignable_values_for :artist do
            request_count += 1
            [allowed_association]
          end
        end

        record.reload
        request_count.should == 0
        record.year = 1975 # change any other attribute to make the record dirty
        record.valid?
        request_count.should == 0
      end

      it 'should allow nil for an association if the record was saved before with a nil association' do
        allowed_association = Artist.create!
        klass = Song.disposable_copy
        record = klass.create!(:artist => nil)
        klass.class_eval do
          assignable_values_for :artist do
            [allowed_association]
          end
        end
        record.should be_valid
      end

      it 'should not allow nil for an association (the "previously saved value") if the record is new' do
        allowed_association = Artist.create!
        klass = Song.disposable_copy
        record = klass.new(:artist => nil)
        klass.class_eval do
          assignable_values_for :artist do
            [allowed_association]
          end
        end
        record.should_not be_valid
      end

      it 'should uncache a stale association before validating' do
        klass = Song.disposable_copy do
          assignable_values_for :artist do
            [] # This example doesn't care about what's assignable. We're only interested in behavior up to the validation.
          end
        end
        association = Artist.create!
        record = klass.new
        record.stub(:artist => association, :artist_id => -1) # This is a stale association: The associated object's id doesn't match the foreign key. This can happen in Rails 2, not Rails 3.
        record.should_receive(:artist).ordered.and_return(association)
        record.valid?
      end

      it 'should not uncache a fresh association before validating' do
        klass = Song.disposable_copy do
          assignable_values_for :artist do
            [] # This example doesn't care about what's assignable. We're only interested in behavior up to the validation.
          end
        end
        association = Artist.create!
        record = klass.new
        record.stub(:artist => association, :artist_id => association.id) # This is a fresh association: The associated object's id matches the foreign key.
        record.should_receive(:artist).with(no_args).and_return(association)
        record.valid?
      end

      context 'when assignable values are provided as an ActiveRecord scope' do
        MyArtist = Artist.disposable_copy
        let(:klass) { Song.disposable_copy }

        before do
          klass.class_eval do
            assignable_values_for :artist do
              if ::ActiveRecord::VERSION::MAJOR < 4
                MyArtist.scoped({})
              else
                MyArtist.all
              end
            end
          end
        end

        it 'allows assigning a record from the scope' do
          artist = MyArtist.create!
          song = klass.new(:artist => artist)
          song.should be_valid
        end

        it 'will not crash during validation when the assigned value is nil' do
          song = klass.new
          expect { song.valid? }.to_not raise_error
          song.errors[:artist_id].should be_present
        end

        it 'should not load all records into memory' do
          unless ::ActiveRecord::VERSION::MAJOR < 3 # somehow rails 2 still initializes Objects during the scope.exists?-call
            initialized_artists_count = 0

            MyArtist.class_eval do
              after_initialize :increase_initialized_count

              define_method :increase_initialized_count do
                initialized_artists_count += 1
              end
            end

            artist = MyArtist.create!
            initialized_artists_count.should == 1

            song = klass.new(:artist => artist)

            song.valid?
            initialized_artists_count.should == 1

            song.assignable_artists
            initialized_artists_count.should == 1

            song.assignable_artists.to_a
            initialized_artists_count.should == 2
          end
        end

        it 'also accepts a model class as the scope' do
          artist = Artist.create!
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              Artist
            end
          end
          klass.new(:artist => artist).should be_valid
        end

        it 'lists assignable values from a model class for a saved record whose association changed' do
          old_artist = Artist.create!
          new_artist = Artist.create!
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              Artist
            end
          end
          record = klass.create!(:artist => old_artist)
          record.artist = new_artist
          record.assignable_artists.to_a.should =~ [old_artist, new_artist]
        end

        it 'accepts an unsaved record built through a has_many association that is used as the scope' do
          artist = Artist.create!
          klass = Song.disposable_copy do
            assignable_values_for :label do
              artist.labels
            end
          end
          klass.new(:label => artist.labels.create!).should be_valid
          klass.new(:label => artist.labels.build).should be_valid
          klass.new(:label => Label.new).should_not be_valid
          klass.new(:label => Artist.create!.labels.create!).should_not be_valid
        end

        context 'with a has_many association as the scope' do

          let(:artist) { Artist.create! }
          let!(:own_label) { artist.labels.create! }
          let!(:other_label) { Artist.create!.labels.create! }

          def song_class(labels)
            Song.disposable_copy do
              assignable_values_for :label do
                labels
              end
            end
          end

          def check_queries_and_instantiations(klass, expected_query_count)
            [[own_label, true], [other_label, false]].each do |label, valid|
              record = klass.new(:label => label)
              queries = nil
              class_names = instantiated_class_names do
                queries = sql_queries { record.valid?.should == valid }
              end
              queries.size.should == expected_query_count
              queries.each { |query| query.should =~ /\ASELECT 1 AS one\b/i }
              class_names.should == []
            end
          end

          it 'accepts records of an unloaded association, checking each with one EXISTS query' do
            klass = song_class(artist.labels)
            artist.labels.should_not be_loaded
            klass.new(:label_id => own_label.id).should be_valid
            klass.new(:label_id => other_label.id).should_not be_valid
            check_queries_and_instantiations(klass, 1)
            artist.labels.should_not be_loaded
          end

          it 'accepts records of a loaded association without queries' do
            artist.labels.load
            klass = song_class(artist.labels)
            # Assigning by foreign key needs a query to load the label, but not to check it
            klass.new(:label_id => own_label.id).should be_valid
            klass.new(:label_id => other_label.id).should_not be_valid
            check_queries_and_instantiations(klass, 0)
          end

          it 'lists the records of the association as assignable values' do
            song_class(artist.labels).new.assignable_labels.to_a.should == [own_label]
          end

        end

        it 'accepts only the identical unsaved record from a loaded has_many association' do
          artist = Artist.create!
          artist.labels.load
          built_label = artist.labels.build
          artist.labels.should be_loaded
          klass = Song.disposable_copy do
            assignable_values_for :label do
              artist.labels
            end
          end
          klass.new(:label => built_label).should be_valid
          klass.new(:label => Label.new).should_not be_valid
        end

        it 'does not match an unsaved record with the id of an allowed record in a loaded scope or an Array' do
          allowed_artist = Artist.create!
          [Artist.where(:id => allowed_artist.id).load, [allowed_artist]].each do |allowed_artists|
            klass = Song.disposable_copy do
              assignable_values_for :artist do
                allowed_artists
              end
            end
            klass.new(:artist => allowed_artist).should be_valid
            klass.new(:artist => Artist.new(:id => allowed_artist.id)).should_not be_valid
          end
        end

        it 'does not match saved records without an id' do
          Artist.create!(:name => 'allowed', :signed => true)
          Artist.create!(:name => 'other', :signed => false)
          allowed_artists = Artist.select(:name).where(:signed => true).load
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              allowed_artists
            end
          end
          artist_without_id = Artist.select(:name).find_by!(:signed => false)
          artist_without_id.id.should be_nil
          klass.new(:artist => artist_without_id).should_not be_valid
          klass.new(:artist => allowed_artists.first).should be_valid
        end

        it 'does not allow a record of the association class if the assignable values are a scope of a subclass' do
          artist = Artist.create!(:signed => true)
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              Artist::AsSigned.where(:signed => true)
            end
          end
          klass.new(:artist => artist).should_not be_valid
          klass.new(:artist => Artist::AsSigned.find(artist.id)).should be_valid
        end
      end

      context 'with single table inheritance' do

        it 'allows a record of a subclass if the assignable values are a scope of the base class' do
          indie_label = IndieLabel.create!
          klass = Song.disposable_copy do
            assignable_values_for :label do
              Label.all
            end
          end
          klass.new(:label => indie_label).should be_valid
          klass.new(:label_id => indie_label.id).should be_valid
        end

        it 'does not allow a record of a sibling subclass if the assignable values are a scope of a subclass' do
          indie_label = IndieLabel.create!
          major_label = MajorLabel.create!
          klass = Song.disposable_copy do
            assignable_values_for :label do
              IndieLabel.all
            end
          end
          klass.new(:label => indie_label).should be_valid
          klass.new(:label => major_label).should_not be_valid
          klass.new(:label_id => major_label.id).should_not be_valid
        end

        it 'validates a polymorphic association to a model with single table inheritance' do
          indie_label = IndieLabel.create!
          major_label = MajorLabel.create!
          klass = Song.disposable_copy do
            assignable_values_for :promoter do
              IndieLabel.all
            end
          end
          record = klass.new(:promoter => indie_label)
          record.promoter_type.should == 'Label'
          record.should be_valid
          klass.new(:promoter_type => 'Label', :promoter_id => indie_label.id).should be_valid
          klass.new(:promoter => major_label).should_not be_valid
          klass.new(:promoter_type => 'Label', :promoter_id => major_label.id).should_not be_valid
        end

      end

      context 'with a polymorphic association' do

        let(:klass) do
          Song.disposable_copy do
            assignable_values_for :promoter do
              Artist.all
            end
          end
        end

        it 'does not allow a record of another class, even if the assignable values contain a record with the same id' do
          artist = Artist.create!
          label = Label.create!(:id => artist.id)
          klass.new(:promoter => artist).should be_valid
          klass.new(:promoter => label).should_not be_valid
          klass.new(:promoter_type => 'Label', :promoter_id => artist.id).should_not be_valid
        end

        it 'does not allow to change only the type of a saved record to another class with the same id' do
          artist = Artist.create!
          Label.create!(:id => artist.id)
          record = klass.create!(:promoter => artist)
          record.promoter_type = 'Label'
          record.should_not be_valid
        end

        it 'does not raise an error when the foreign key of a saved record changes' do
          record = klass.create!(:promoter => Artist.create!)
          record.promoter = Artist.create!
          expect { record.valid? }.to_not raise_error
          record.should be_valid
          record.promoter = Label.create!
          record.should_not be_valid
        end

        it 'lists a previously saved record of another class as assignable after the association changed' do
          label = Label.create!
          artist = Artist.create!
          record = Song.disposable_copy.create!(:promoter => label)
          record = klass.find(record.id)
          record.promoter = artist
          record.assignable_promoters.should =~ [label, artist]
          record.assignable_promoters(:include_old_value => false).to_a.should == [artist]
        end

        it 'considers a type without a foreign key to be blank' do
          klass.new(:promoter_type => 'Artist').should_not be_valid
          klass_allowing_blank = Song.disposable_copy do
            assignable_values_for :promoter, :allow_blank => true do
              Artist.all
            end
          end
          klass_allowing_blank.new(:promoter_type => 'Artist').should be_valid
        end

        it 'does not allow an id without a type, even if the :allow_blank option is set' do
          klass_allowing_blank = Song.disposable_copy do
            assignable_values_for :promoter, :allow_blank => true do
              Artist.all
            end
          end
          klass_allowing_blank.new(:promoter_id => Artist.create!.id).should_not be_valid
        end

        it 'lists assignable values after the association changed if the saved record had an id without a type' do
          artist = Artist.create!
          record = klass.create!(:promoter => artist)
          record.update_columns(:promoter_type => nil)
          record.promoter = artist
          record.should be_valid
          record.assignable_promoters.to_a.should == [artist]
        end

      end

      context 'when the foreign key points to a record that the association cannot load' do

        def song_class(options = {})
          Song.disposable_copy do
            assignable_values_for :venue, options do
              Venue.all
            end
          end
        end

        it 'does not allow a record that is hidden by the default scope of the associated model' do
          trashed_venue = Venue.create!(:trashed => true)
          song_class.new(:venue_id => trashed_venue.id).should_not be_valid
          song_class(:allow_blank => true).new(:venue_id => trashed_venue.id).should_not be_valid
          song_class(:allow_blank => lambda { true }).new(:venue_id => trashed_venue.id).should_not be_valid
        end

        it 'does not allow a hidden record for a saved record that had no association before' do
          trashed_venue = Venue.create!(:trashed => true)
          record = song_class.create!(:venue => Venue.create!)
          record.update_column(:venue_id, nil)
          record.venue_id = trashed_venue.id
          record.should_not be_valid
        end

        it 'does not allow a record that is hidden by a scope on the belongs_to association' do
          signed_artist = Artist.create!(:signed => true)
          unsigned_artist = Artist.create!(:signed => false)
          klass = Song.disposable_copy do
            belongs_to :artist, lambda { where(:signed => true) }
            assignable_values_for :artist, :allow_blank => true do
              Artist.all
            end
          end
          klass.new(:artist_id => signed_artist.id).should be_valid
          klass.new(:artist_id => unsigned_artist.id).should_not be_valid
        end

        it 'does not allow an id that does not exist' do
          missing_id = Venue.unscoped.maximum(:id).to_i + 1
          song_class.new(:venue_id => missing_id).should_not be_valid
          song_class(:allow_blank => true).new(:venue_id => missing_id).should_not be_valid
        end

        it 'attaches the error to the foreign key' do
          record = song_class(:allow_blank => true).new(:venue_id => Venue.create!(:trashed => true).id)
          record.valid?
          record.errors[:venue_id].should == [I18n.t('errors.messages.inclusion')]
        end

        it 'allows a saved reference to a hidden record as long as the foreign key does not change' do
          venue = Venue.create!
          record = song_class.create!(:venue => venue)
          venue.update_column(:trashed, true)
          record = song_class.find(record.id)
          record.venue.should be_nil
          record.year = 1975 # change any other attribute to make the record dirty
          record.should be_valid

          record.venue_id = Venue.create!(:trashed => true).id
          record.should_not be_valid
        end

        it 'allows a saved reference to a deleted record as long as the foreign key does not change' do
          venue = Venue.create!
          other_venue = Venue.create!
          record = song_class.create!(:venue => venue)
          Venue.delete_all
          record = song_class.find(record.id)
          record.venue.should be_nil
          record.year = 1975 # change any other attribute to make the record dirty
          record.should be_valid

          record.venue_id = other_venue.id
          record.should_not be_valid
        end

        it 'skips the validation if assignable values are delegated to an unavailable delegate' do
          klass = Song.disposable_copy do
            assignable_values_for :venue, :through => lambda { nil }
          end
          klass.new(:venue_id => Venue.create!(:trashed => true).id).should be_valid
        end

        it 'does not allow a hidden record if assignable values are delegated to an available delegate' do
          venue = Venue.create!
          trashed_venue = Venue.create!(:trashed => true)
          delegate = Object.new
          delegate.define_singleton_method(:assignable_song_venues) { Venue.unscoped.all }
          klass = Song.disposable_copy do
            assignable_values_for :venue, :through => lambda { delegate }
          end
          klass.new(:venue_id => venue.id).should be_valid
          klass.new(:venue_id => trashed_venue.id).should_not be_valid
          klass_allowing_blank = Song.disposable_copy do
            assignable_values_for :venue, :allow_blank => true, :through => lambda { delegate }
          end
          klass_allowing_blank.new(:venue_id => venue.id).should be_valid
          klass_allowing_blank.new(:venue_id => trashed_venue.id).should_not be_valid
        end

        it 'does not allow to remove a saved reference to a hidden record without the :allow_blank option' do
          venue = Venue.create!
          record = song_class.create!(:venue => venue)
          venue.update_column(:trashed, true)
          record = song_class.find(record.id)
          record.venue_id = nil
          record.should_not be_valid
        end

      end

      context 'with a blank foreign key' do

        it 'allows a blank foreign key if the :allow_blank option is set' do
          klass = Song.disposable_copy do
            assignable_values_for :venue, :allow_blank => true do
              Venue.all
            end
          end
          klass.new(:venue_id => nil).should be_valid
        end

        it 'does not allow a blank foreign key without the :allow_blank option' do
          klass = Song.disposable_copy do
            assignable_values_for :venue do
              Venue.all
            end
          end
          klass.new(:venue_id => nil).should_not be_valid
        end

        it 'allows a blank foreign key without the :allow_blank option if the assignable values contain nil' do
          klass = Song.disposable_copy do
            assignable_values_for :venue do
              [nil]
            end
          end
          klass.new(:venue_id => nil).should be_valid
          # A foreign key that the association cannot load is not blank, even though the association returns nil
          klass.new(:venue_id => Venue.create!(:trashed => true).id).should_not be_valid
        end

        it 'does not allow to assign a new record that is not assignable to a saved record without an association' do
          klass = Song.disposable_copy do
            assignable_values_for :venue, :allow_blank => true do
              Venue.all
            end
          end
          record = klass.create!
          record.venue = Venue.new
          record.venue_id.should be_nil
          record.should_not be_valid
        end

        it 'does not allow to assign a new record that is saved separately before validation to a saved record without an association' do
          allowed_venue = Venue.create!
          klass = Song.disposable_copy do
            assignable_values_for :venue, :allow_blank => true do
              Venue.where(:id => allowed_venue.id)
            end
          end
          record = klass.find(klass.create!.id)
          venue = Venue.new
          record.venue = venue
          venue.save!
          record.venue_id.should be_nil
          record.should_not be_valid
        end

      end

      context 'with a custom primary key' do

        let(:klass) do
          Song.disposable_copy do
            belongs_to :named_artist, :class_name => 'Artist', :foreign_key => 'genre', :primary_key => 'name'

            assignable_values_for :named_artist do
              Artist.where(:signed => true)
            end
          end
        end

        it 'validates the association' do
          signed_artist = Artist.create!(:name => 'signed', :signed => true)
          unsigned_artist = Artist.create!(:name => 'unsigned', :signed => false)
          klass.new(:named_artist => signed_artist).should be_valid
          klass.new(:named_artist => unsigned_artist).should_not be_valid
          klass.new(:genre => 'missing').should_not be_valid
        end

        it 'lists a previously saved record as assignable after the association changed' do
          signed_artist = Artist.create!(:name => 'signed', :signed => true)
          unsigned_artist = Artist.create!(:name => 'unsigned', :signed => false)
          record = Song.disposable_copy.create!(:genre => 'unsigned')
          record = klass.find(record.id)
          record.should be_valid
          record.named_artist = signed_artist
          record.should be_valid
          record.assignable_named_artists.should =~ [unsigned_artist, signed_artist]
        end

        it 'does not validate a saved reference again while the loaded record matches the foreign key' do
          Artist.create!(:name => 'unsigned', :signed => false)
          record = Song.disposable_copy.create!(:genre => 'unsigned')
          record = klass.find(record.id)
          record.named_artist.should be_present # load the association
          record.year = 1975 # change any other attribute to make the record dirty
          record.should be_valid
        end

      end

      it 'raises an error for a belongs_to association with a composite foreign key' do
        composite_key = ActiveRecord::VERSION::STRING >= '7.2' ? { :foreign_key => [:artist_id, :year] } : { :query_constraints => [:artist_id, :year] }
        expect do
          Song.disposable_copy do
            belongs_to :composite_artist, :class_name => 'Artist', **composite_key
            assignable_values_for :composite_artist do
              Artist.all
            end
          end
        end.to raise_error(AssignableValues::UnsupportedAssociation)
      end

      context 'with a default' do

        let!(:signed_artist) { Artist.create!(:signed => true) }
        let!(:unsigned_artist) { Artist.create!(:signed => false) }

        it 'assigns the default record to a new record' do
          default_artist = signed_artist
          klass = Song.disposable_copy do
            assignable_values_for :artist, :default => lambda { default_artist } do
              Artist.where(:signed => true)
            end
          end
          record = klass.new
          record.artist.should == signed_artist
          record.should be_valid
        end

        it 'assigns the secondary default record if the default record is not assignable' do
          default_artist = unsigned_artist
          secondary_default_artist = signed_artist
          klass = Song.disposable_copy do
            assignable_values_for :artist, :default => lambda { default_artist }, :secondary_default => lambda { secondary_default_artist } do
              Artist.where(:signed => true)
            end
          end
          record = klass.new
          record.artist.should == signed_artist
          record.should be_valid
        end

        it 'does not allow a default record that is not assignable' do
          default_artist = unsigned_artist
          klass = Song.disposable_copy do
            assignable_values_for :artist, :default => lambda { default_artist } do
              Artist.where(:signed => true)
            end
          end
          record = klass.new
          record.artist.should == unsigned_artist
          record.should_not be_valid
          record.errors[:artist_id].should == [I18n.t('errors.messages.inclusion')]
        end

      end

      context 'database queries during validation' do

        it 'does not load an association delegate for a blank reference with the :allow_blank option' do
          label = Label.create!
          klass = Song.disposable_copy do
            assignable_values_for :venue, :through => :label, :allow_blank => true
          end
          record = klass.new(:label_id => label.id)
          queries = sql_queries { record.valid?.should == true }
          queries.should == []
        end

        let(:artist_song_class) do
          Song.disposable_copy do
            assignable_values_for :artist do
              Artist.all
            end
          end
        end

        let(:promoter_song_class) do
          Song.disposable_copy do
            assignable_values_for :promoter do
              Artist.all
            end
          end
        end

        it 'does not need more queries than before when the foreign key of a saved record has not changed' do
          record = artist_song_class.create!(:artist => Artist.create!)
          record = artist_song_class.find(record.id)
          record.year = 1975 # change any other attribute to make the record dirty
          queries = sql_queries { record.valid?.should == true }
          # Before validation was based on the foreign key, it loaded the association (1 query)
          queries.size.should == 0
        end

        it 'needs fewer queries than before when the foreign key of a saved record changes to an assignable record' do
          record = artist_song_class.create!(:artist => Artist.create!)
          new_artist = Artist.create!
          record = artist_song_class.find(record.id)
          record.artist_id = new_artist.id
          queries = sql_queries { record.valid?.should == true }
          # Before validation was based on the foreign key, it loaded the association, loaded the
          # previously saved record and checked whether the new record is assignable (3 queries).
          # Now it loads the association and checks whether the new record is assignable.
          queries.size.should == 2
        end

        it 'does not need more queries than an association load and an existence check when a polymorphic foreign key changes' do
          record = promoter_song_class.create!(:promoter => Artist.create!)
          new_promoter = Artist.create!
          record = promoter_song_class.find(record.id)
          record.promoter_id = new_promoter.id
          queries = sql_queries { record.valid?.should == true }
          # Before validation was based on the foreign key, it crashed in this case. Loading
          # the association and checking whether the new record is assignable takes 2 queries.
          queries.size.should == 2
        end

        it 'loads the association and checks whether it is assignable for a new record with a foreign key' do
          artist = Artist.create!
          record = artist_song_class.new(:artist_id => artist.id)
          queries = sql_queries { record.valid?.should == true }
          # One query loads the association from the foreign key, one checks whether the artist is assignable
          queries.size.should == 2
          queries.last.should =~ /\ASELECT 1 AS one\b/i
        end

        it 'only checks whether an assigned record is assignable for a new record' do
          record = artist_song_class.new(:artist => Artist.create!)
          queries = sql_queries { record.valid?.should == true }
          queries.size.should == 1
          queries.first.should =~ /\ASELECT 1 AS one\b/i
        end

        it 'does not look up the previously saved record separately when listing assignable values for an unchanged reference' do
          record = artist_song_class.create!(:artist => Artist.create!)
          record = artist_song_class.find(record.id)
          queries = sql_queries { record.assignable_artists.to_a }
          # One query loads the association (it is the previously saved record, since the reference
          # is unchanged), one checks whether it is still assignable, one loads the assignable artists
          queries.size.should == 3

          record = artist_song_class.find(record.id)
          record.artist # load the association
          queries = sql_queries { record.assignable_artists }
          # Only the check whether the previously saved artist is still assignable
          queries.size.should == 1
          queries.first.should =~ /\ASELECT 1 AS one\b/i
        end

        it 'does not reload an assigned record with unsaved changes' do
          artist = Artist.create!(:name => 'original')
          record = artist_song_class.create!(:artist => Artist.create!)
          record = artist_song_class.find(record.id)
          record.artist = artist
          artist.name = 'changed'
          queries = sql_queries { record.valid?.should == true }
          record.artist.should equal(artist)
          artist.name.should == 'changed'
          artist.should be_changed
          # Only the query checking whether the artist is assignable may run
          queries.size.should == 1
          queries.first.should =~ /\ASELECT 1 AS one\b/i
        end

      end

      context 'when assignable values are a relation' do

        it 'checks an assigned record against a loaded relation without querying the database or reloading the relation' do
          allowed_artist = Artist.create!
          forbidden_artist = Artist.create!
          allowed_artists = Artist.where(:id => allowed_artist.id).load
          loaded_records = allowed_artists.records
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              allowed_artists
            end
          end
          allowed_record = klass.new(:artist => allowed_artist)
          forbidden_record = klass.new(:artist => forbidden_artist)

          queries = sql_queries do
            allowed_record.valid?.should == true
            forbidden_record.valid?.should == false
          end

          queries.should == []
          allowed_artists.should be_loaded
          allowed_artists.records.should equal(loaded_records)
        end

        it 'checks a foreign key against a loaded relation from a delegate without querying the database for the check' do
          allowed_artist = Artist.create!
          forbidden_artist = Artist.create!
          allowed_artists = Artist.where(:id => allowed_artist.id).load
          loaded_records = allowed_artists.records
          delegate = Object.new
          delegate.define_singleton_method(:assignable_song_artists) { allowed_artists }
          klass = Song.disposable_copy do
            assignable_values_for :artist, :through => lambda { delegate }
          end

          [[allowed_artist, true], [forbidden_artist, false]].each do |artist, valid|
            record = klass.new(:artist_id => artist.id)
            queries = sql_queries { record.valid?.should == valid }
            # The only query loads the association from the foreign key (SELECT "artists".* ...).
            # Checking whether the artist is in the loaded relation needs no query.
            queries.size.should == 1
            queries.first.should_not =~ /\ASELECT 1 AS one\b/i
            queries.first.should =~ /\ASELECT .*artists.*\.\*/i
          end

          allowed_artists.should be_loaded
          allowed_artists.records.should equal(loaded_records)
        end

        it 'checks an unloaded relation with a single EXISTS query and does not instantiate its records' do
          signed_artist = Artist.create!(:signed => true)
          unsigned_artist = Artist.create!(:signed => false)
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              Artist.where(:signed => true)
            end
          end

          [[signed_artist, true], [unsigned_artist, false]].each do |artist, valid|
            record = klass.new(:artist => artist)
            queries = nil
            class_names = instantiated_class_names do
              queries = sql_queries { record.valid?.should == valid }
            end
            queries.size.should == 1
            queries.first.should =~ /\ASELECT 1 AS one\b/i
            class_names.should_not include('Artist')
          end
        end

        # A relation with limit, offset or having is loaded to check whether it includes a record.
        it 'respects the limit of a relation' do
          artists = 3.times.map { Artist.create! }
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              Artist.order(:id).limit(2)
            end
          end
          klass.new(:artist => artists[0]).should be_valid
          klass.new(:artist => artists[1]).should be_valid
          klass.new(:artist => artists[2]).should_not be_valid
        end

        it 'respects the offset of a relation' do
          artists = 3.times.map { Artist.create! }
          klass = Song.disposable_copy do
            assignable_values_for :artist do
              Artist.order(:id).offset(1)
            end
          end
          klass.new(:artist => artists[0]).should_not be_valid
          klass.new(:artist => artists[1]).should be_valid
          klass.new(:artist => artists[2]).should be_valid
        end

      end

    end

    context 'when delegating using the :through option' do

      it 'should obtain allowed values from a method with the given name' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :through => :delegate
          def delegate
            Class.new do
              def assignable_song_genres
                %w[pop rock]
              end
            end.new
          end
        end
        klass.new(:genre => 'pop').should be_valid
        klass.new(:genre => 'disallowed value').should_not be_valid
      end

      it 'should be able to delegate to a lambda, which is evaluated in the context of the record instance' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :through => lambda { delegate }
          def delegate
            Class.new do
              def assignable_song_genres
                %w[pop rock]
              end
            end.new
          end
        end

        klass.new(:genre => 'pop').should be_valid
        klass.new(:genre => 'disallowed value').should_not be_valid
      end

      it 'should generate a legal getter name for a namespaced model (bugfix)' do
        klass = Recording::Vinyl.disposable_copy do
          assignable_values_for :year, :through => :delegate
          def delegate
            Class.new do
              def assignable_recording_vinyl_years
                [1977, 1980, 1983]
              end
            end.new
          end
        end
        klass.new.assignable_years.should == [1977, 1980, 1983]
      end

      it 'should not request the list of assignable values during validation if the association has not changed' do
        allowed_association = Artist.create!
        klass = Song.disposable_copy
        request_count = 0

        delegate = Class.new do
          define_method :assignable_song_artists do
            request_count += 1
            [allowed_association]
          end
        end.new

        record = klass.create!(:artist => allowed_association)

        klass.class_eval do
          assignable_values_for :artist, :through => lambda { delegate }
        end

        request_count.should == 0

        record.reload
        record.year = 1975 # change any other attribute to make the record dirty
        record.valid?
        request_count.should == 0
      end

      context 'when a belongs_to restriction reads its values from another restriction with a delegate' do

        let(:power) do
          power = Object.new
          def power.assignable_song_artists
            Artist.where(:signed => true)
          end
          power
        end

        it 'validates against those values when the delegate is present, and skips the validation when it is blank' do
          klass = Song.disposable_copy do
            attr_accessor :power
            belongs_to :featured_artist, :class_name => 'Artist', :foreign_key => 'promoter_id'
            assignable_values_for :artist, :allow_blank => true, :through => :power
            assignable_values_for :featured_artist do
              assignable_artists
            end
          end
          signed_artist = Artist.create!(:signed => true)
          unsigned_artist = Artist.create!(:signed => false)

          klass.new(:featured_artist => signed_artist, :power => power).should be_valid
          record = klass.new(:featured_artist => unsigned_artist, :power => power)
          record.should_not be_valid
          record.errors[:promoter_id].should be_present

          record = klass.new(:featured_artist => unsigned_artist)
          expect { record.valid?.should == true }.to_not raise_error
          record.errors.should be_empty
        end

        it 'skips the validation when its own delegate reads values through another blank delegate' do
          featured_power = Object.new
          def featured_power.assignable_song_featured_artists(song)
            song.assignable_artists
          end
          klass = Song.disposable_copy do
            attr_accessor :power
            belongs_to :featured_artist, :class_name => 'Artist', :foreign_key => 'promoter_id'
            assignable_values_for :artist, :allow_blank => true, :through => :power
            assignable_values_for :featured_artist, :through => lambda { featured_power }
          end
          signed_artist = Artist.create!(:signed => true)
          unsigned_artist = Artist.create!(:signed => false)

          klass.new(:featured_artist => signed_artist, :power => power).should be_valid
          klass.new(:featured_artist => unsigned_artist, :power => power).should_not be_valid

          record = klass.new(:featured_artist => unsigned_artist)
          expect { record.valid?.should == true }.to_not raise_error
          record.errors.should be_empty
        end

      end

      context 'when the delegation method returns nil' do
        let(:klass) do
          Song.disposable_copy do
            assignable_values_for :genre, :through => proc { nil }
          end
        end

        it 'should skip the validation' do
          klass.new(:genre => 'pop').should be_valid
        end

        it 'should still be able to humanize values on the instance' do
          klass.new(:genre => 'pop').humanized_genre.should == 'Pop music'
        end
      end

    end

    context 'with :default option' do

      it 'should allow to set a default' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'pop' do
            %w[pop rock]
          end
        end
        klass.new.genre.should == 'pop'
      end

      it 'should allow to set a default through a lambda' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => lambda { 'pop' } do
            %w[pop rock]
          end
        end
        klass.new.genre.should == 'pop'
      end

      it 'should evaluate a lambda default in the context of the record instance' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => lambda { default_genre } do
            %w[pop rock]
          end
          def default_genre
            'pop'
          end
        end
        klass.new.genre.should == 'pop'
      end

    end

    context 'with :secondary_default option' do

      it 'should set a secondary default value if the primary value is not assignable' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'techno', :secondary_default => 'rock' do
            %w[pop rock]
          end
        end
        klass.new.genre.should == 'rock'
      end

      it 'should not change the default value if the default value is assignable' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'pop', :secondary_default => 'rock' do
            %w[pop rock]
          end
        end
        klass.new.genre.should == 'pop'
      end

      it "should not change the primary default if the secondary default value isn't assignable either" do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'techno', :secondary_default => 'jazz' do
            %w[pop rock]
          end
        end
        klass.new.genre.should == 'techno'
      end

      it 'should raise an error if used without a :default option' do
        expect do
          Song.disposable_copy do
            assignable_values_for :genre, :secondary_default => 'pop' do
              %w[pop rock]
            end
          end
        end.to raise_error(AssignableValues::NoDefault)
      end

      it 'should allow to set a secondary default through a lambda' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'techno', :secondary_default => lambda { 'pop' } do
            %w[pop rock]
          end
        end
        klass.new.genre.should == 'pop'
      end

      it 'should evaluate a secondary lambda default in the context of the record instance' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'techno', :secondary_default => lambda { default_genre } do
            %w[pop rock]
          end
          def default_genre
            'pop'
          end
        end
        klass.new.genre.should == 'pop'
      end

      it "should not raise an error or change the primary default if assignable values are retrieved through a delegate, and the delegate is nil" do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'techno', :secondary_default => 'pop', :through => lambda { nil }
        end
        expect do
          klass.new.genre.should == 'techno'
        end.to_not raise_error
      end

      it 'should not cause the list of assignable values to be evaluated if the :secondary_default option is not used' do
        klass = Song.disposable_copy do
          assignable_values_for :genre, :default => 'techno' do
            raise "block called!"
          end
        end
        expect do
          klass.new.genre.should == 'techno'
        end.to_not raise_error
      end

    end

    context 'when generating methods to list assignable values' do

      it 'should generate an instance method returning a list of assignable values' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            %w[pop rock]
          end
        end
        klass.new.assignable_genres.should == %w[pop rock]
      end

      it 'should work with ranges' do
        klass = Song.disposable_copy do
          assignable_values_for :year do
            1999..2001
          end
        end
        klass.new.assignable_years.should == [1999, 2000, 2001]
      end

      it 'should evaluate the value block in the context of the record instance' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            genres
          end
          def genres
            %w[pop rock]
          end
        end
        klass.new.assignable_genres.should == %w[pop rock]
      end

      it 'returns an array when the value block returns a single value' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            'techno'
          end
        end

        klass.new.assignable_genres.should == ['techno']
      end

      it 'returns an empty array when the value block returns nothing' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            nil
          end
        end

        klass.new.assignable_genres.should == []
      end

      it 'should not return saved value twice (BUGFIX)' do
        klass = Song.disposable_copy do
          assignable_values_for :multi_genres, :multiple => true do
            %w[pop rock]
          end
        end
        record = klass.create!(:multi_genres => ['pop'])
        record.assignable_multi_genres.should eq ['pop', 'rock']
      end

      it 'should prepend a previously saved value to the top of the list, even if is no longer allowed' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            %w[pop rock]
          end

          assignable_values_for :multi_genres, :multiple => true do
            %w[pop rock]
          end
        end
        record = klass.create!(:genre => 'pop', :multi_genres => ['rock'])
        klass.update_all(:genre => 'ballad') # update without validation for the sake of this test
        record.reload.assignable_genres.should == %w[ballad pop rock]

        humanized_genres = record.humanized_assignable_genres
        humanized_genres.collect(&:value).should == %w[ballad pop rock]
        humanized_genres.collect(&:humanized).should == ['Ballad', 'Pop music', 'Rock music']
        humanized_genres.collect(&:to_s).should == ['Ballad', 'Pop music', 'Rock music']

        record.multi_genres = %w[ballad classic]
        save_without_validation(record) # update without validation for the sake of this test
        record.reload.multi_genres.should == %w[ballad classic]

        humanized_multi_genres = record.humanized_assignable_multi_genres
        humanized_multi_genres.collect(&:value).should == %w[ballad classic pop rock]
        humanized_multi_genres.collect(&:humanized).should == ['Ballad', 'Classic', 'Pop music', 'Rock music']
        humanized_multi_genres.collect(&:to_s).should == ['Ballad', 'Classic', 'Pop music', 'Rock music']
      end

      it 'should not prepend a previously saved value to the top of the list if it is still allowed (bugfix)' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            %w[pop rock]
          end
        end
        record = klass.create!(:genre => 'rock')
        record.assignable_genres.should == %w[pop rock]
      end

      it "should not prepend a previously saved blank value to the top of the list (because our forms already have collection_select with include_blank: '<prompt>')" do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            %w[pop rock]
          end
        end
        record = klass.create!(:genre => 'pop')
        klass.update_all(:genre => '') # update without validation for the sake of this test
        record.reload.assignable_genres.should == ['pop', 'rock']
      end

      it 'should not prepend nil to the top of the list if the record was never saved' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            %w[pop rock]
          end
        end
        record = klass.new(:genre => 'pop')
        record.genre_was.should be_nil
        record.assignable_genres.should == ['pop', 'rock']
      end

      it 'should allow omitting a previously saved value with :include_old_value => false option' do
        klass = Song.disposable_copy do
          assignable_values_for :genre do
            %w[pop rock]
          end

          assignable_values_for :multi_genres, :multiple => true do
            %w[pop rock]
          end
        end
        record = klass.create!(:genre => 'pop', :multi_genres => ['rock'])
        klass.update_all(:genre => 'ballad') # update without validation for the sake of this test
        record.reload.assignable_genres(:include_old_value => false).should == %w[pop rock]

        humanized_genres = record.humanized_assignable_genres(:include_old_value => false)
        humanized_genres.collect(&:value).should == %w[pop rock]
        humanized_genres.collect(&:humanized).should == ['Pop music', 'Rock music']
        humanized_genres.collect(&:to_s).should == ['Pop music', 'Rock music']

        record.multi_genres = %w[ballad classic]
        save_without_validation(record) # update without validation for the sake of this test
        record.reload.multi_genres.should == %w[ballad classic]

        humanized_multi_genres = record.humanized_assignable_multi_genres(:include_old_value => false)
        humanized_multi_genres.collect(&:value).should == %w[pop rock]
        humanized_multi_genres.collect(&:humanized).should == ['Pop music', 'Rock music']
        humanized_multi_genres.collect(&:to_s).should == ['Pop music', 'Rock music']
      end

      it 'should allow omitting a previously saved association' do
        allowed_association = Artist.create!
        disallowed_association = Artist.create!
        klass = Song.disposable_copy

        record = klass.create!(:artist => disallowed_association)
        klass.class_eval do
          assignable_values_for :artist do
            [allowed_association]
          end
        end
        record.assignable_artists(:include_old_value => false).should =~ [allowed_association]
      end

      context 'if the :allow_blank option is set to true' do

        before :each do
          @klass = Song.disposable_copy do
            assignable_values_for :genre, :allow_blank => true do
              %w[pop rock]
            end
          end
        end

        it "should not prepend nil to the list for an unsaved record (because we'd rather use include_blank: '<prompt>' in collection_select)" do
          record = @klass.new
          record.assignable_genres.should == ['pop', 'rock']
        end

      end

      context 'humanization' do

        it 'should define a method that return pairs of values and their humanization' do
          klass = Song.disposable_copy do
            assignable_values_for :genre do
              %w[pop rock]
            end

            assignable_values_for :multi_genres, :multiple => true do
              %w[pop rock]
            end
          end
          genres = klass.new.humanized_assignable_genres
          genres.collect(&:value).should == ['pop', 'rock']
          genres.collect(&:humanized).should == ['Pop music', 'Rock music']
          genres.collect(&:to_s).should == ['Pop music', 'Rock music']

          multi_genres = klass.new.humanized_assignable_multi_genres
          multi_genres.collect(&:humanized).should == ['Pop music', 'Rock music']
        end

        it 'should use String#humanize as a default translation' do
          klass = Song.disposable_copy do
            assignable_values_for :genre do
              %w[electronic]
            end
          end
          klass.new.humanized_assignable_genres.collect(&:humanized).should == ['Electronic']
        end

        it 'should allow to define humanizations for values that are not strings' do
          klass = Song.disposable_copy do
            assignable_values_for :year do
              [1977, 1980, 1983]
            end
          end
          years = klass.new.humanized_assignable_years
          years.collect(&:value).should == [1977, 1980, 1983]
          years.collect(&:humanized).should == ['The year a new hope was born', 'The year the Empire struck back', 'The year the Jedi returned']
        end

        it 'should properly look up humanizations for namespaced models' do
          klass = Recording::Vinyl.disposable_copy do
            assignable_values_for :year do
              [1977, 1980, 1983]
            end
          end
          years = klass.new.humanized_assignable_years
          years.collect(&:humanized).should == ['The year a new hope was born', 'The year the Empire struck back', 'The year the Jedi returned']
        end

        context 'when inheriting from a model with defined assignable_values' do

          let(:base_class) do
            Class.new(Song) do
              assignable_values_for :year do
                [1977, 1980, 1983]
              end
            end
          end

          it 'allows to override humanization for inherited values' do
            Song::SeriousRepresentation = Class.new(base_class)

            years = Song::SeriousRepresentation.new.humanized_assignable_years
            years.collect(&:humanized).should == ['year 1977', 'year 1980', 'year 1983']
          end

          it 'looks up humanization in parent classes if the translation is not overridden' do
            Song::Extension = Class.new(base_class)
            Song::ExtendedExtension = Class.new(Song::Extension)

            years_1 = Song::Extension.new.humanized_assignable_years
            years_1.collect(&:humanized).should == ['The year a new hope was born', 'The year the Empire struck back', 'The year the Jedi returned']

            years_2 = Song::ExtendedExtension.new.humanized_assignable_years
            years_2.collect(&:humanized).should == ['The year a new hope was born', 'The year the Empire struck back', 'The year the Jedi returned']
          end

        end

      end

      context 'with :through option' do

        it 'should retrieve assignable values from the given method' do
          klass = Song.disposable_copy do
            assignable_values_for :genre, :through => :delegate
            def delegate
              @delegate ||= 'delegate'
            end
          end
          record = klass.new
          record.delegate.should_receive(:assignable_song_genres).and_return %w[pop rock]
          record.assignable_genres.should == %w[pop rock]
        end

        it "should pass the record to the given method if the delegate's query method takes an argument" do
          delegate = Object.new
          def delegate.assignable_song_genres(record)
            record_received(record)
            %w[pop rock]
          end
          klass = Song.disposable_copy do
            assignable_values_for :genre, :through => :delegate
            define_method :delegate do
              delegate
            end
          end
          record = klass.new
          delegate.should_receive(:record_received).with(record)
          record.assignable_genres.should ==  %w[pop rock]
        end

        it "should call the given method on the delegate if the delegate's query method takes no arguments" do
          delegate = Object.new
          def delegate.assignable_song_genres
            no_record_received
            %w[pop rock]
          end
          klass = Song.disposable_copy do
            assignable_values_for :genre, :through => :delegate
            define_method :delegate do
              delegate
            end
          end
          record = klass.new
          delegate.should_receive(:no_record_received)
          record.assignable_genres.should ==  %w[pop rock]
        end

        it "should pass the record to the given method if the delegate's query method takes variable arguments" do
          delegate = Object.new
          def delegate.assignable_song_genres(*records)
            record_received(*records)
            %w[pop rock]
          end
          klass = Song.disposable_copy do
            assignable_values_for :genre, :through => :delegate
            define_method :delegate do
              delegate
            end
          end
          record = klass.new
          delegate.should_receive(:record_received).with(record)
          record.assignable_genres.should ==  %w[pop rock]
        end

        it "should raise an error if the delegate's query method takes more than one argument" do
          delegate = Object.new
          def delegate.assignable_song_genres(record, other_arg)
            %w[pop rock]
          end
          klass = Song.disposable_copy do
            assignable_values_for :genre, :through => :delegate
            define_method :delegate do
              delegate
            end
          end
          record = klass.new
          expect{record.assignable_genres}.to raise_error(ArgumentError)
        end

        it 'should raise an error if the given method returns nil' do
          klass = Song.disposable_copy do
            assignable_values_for :genre, :through => :delegate
            def delegate
              nil
            end
          end
          expect { klass.new.assignable_genres }.to raise_error(AssignableValues::DelegateUnavailable)
        end
      end
    end
  end
end
