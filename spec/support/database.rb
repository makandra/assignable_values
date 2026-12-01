database = Gemika::Database.new
database.connect

database.rewrite_schema! do

  create_table :artists do |t|
    t.string :name
    t.boolean :signed, :default => false
  end

  create_table :labels do |t|
    t.string :type
    t.integer :artist_id
  end

  create_table :venues do |t|
    t.boolean :trashed, :default => false
  end

  create_table :songs do |t|
    t.integer :artist_id
    t.integer :label_id
    t.integer :venue_id
    t.string :promoter_type
    t.integer :promoter_id
    t.string :genre
    t.integer :year
    t.integer :duration
    if defined?(Mysql2)
      t.string :multi_genres
    else
      t.string :multi_genres, :array => true
    end
    t.json :metadata
  end

  create_table :vinyl_recordings do |t|
    t.integer :year
  end

end
