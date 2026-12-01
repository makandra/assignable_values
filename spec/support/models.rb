class Artist < ActiveRecord::Base

  has_many :songs
  has_many :labels

end

class Label < ActiveRecord::Base
end

class IndieLabel < Label
end

class MajorLabel < Label
end

class Venue < ActiveRecord::Base

  default_scope { where(:trashed => false) }

end

class Song < ActiveRecord::Base

  belongs_to :artist
  belongs_to :label
  belongs_to :venue
  belongs_to :promoter, :polymorphic => true

  attr_accessor :virtual_sub_genre, :virtual_sub_genres, :virtual_multi_genres

  if ActiveRecord::VERSION::MAJOR < 4 || !Song.new(:multi_genres => ['test']).multi_genres.is_a?(Array)
    # Rails 4 or not postgres
    serialize :multi_genres
  end

end

class Artist::AsSigned < ActiveType::Record[Artist]
end

class Artist::AsForm < ActiveType::Record[Artist]
end

module Recording
  class Vinyl < ActiveRecord::Base
    self.table_name = 'vinyl_recordings'
  end
end
