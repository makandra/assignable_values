module AssignableValues
  module ActiveRecord
    module Restriction
      class BelongsToAssociation < Base

        def initialize(*)
          super
          if @options[:multiple]
            raise "Option :multiple is not allowed for restricting belongs_to associations."
          end
          if association_id_method.is_a?(Array)
            raise UnsupportedAssociation, "Cannot restrict #{model.name}##{property}: belongs_to associations with a composite foreign key are not supported."
          end
        end

        # The association reader returns nil both for a blank foreign key and for a foreign key that
        # points to a record the association cannot load. So when it returns nil, the foreign key decides.
        def validate_record(record)
          # A saved reference is only validated again when it changes. So a reference to a record that
          # was deleted or is now hidden stays valid until someone changes it.
          return if saved_reference_untouched?(record)

          value = current_value(record)
          nothing_referenced = value.nil? && association_id(record).blank?
          return if nothing_referenced && allow_blank?(record)

          # Like all restrictions with a delegate, skip the validation when the delegate is blank.
          return if delegate? && delegate(record).blank?

          valid = if value
            # A record is assigned or loaded.
            included_in_assignable_values?(record, value)
          elsif nothing_referenced
            # Blank is not allowed, unless the assignable values contain nil.
            included_in_assignable_values?(record, nil)
          else
            # The foreign key points to a record the association cannot load, because it does not exist
            # or is hidden by a default_scope or by a scope on the belongs_to association.
            false
          end

          unless valid
            record.errors.add(error_property, not_included_error_message)
          end
        rescue DelegateUnavailable
          # The values may come from another restriction whose delegate is blank. Skip the validation then, too.
        end

        private

        def reflection
          model.reflect_on_association(property)
        end

        def association_id_method
          reflection.foreign_key
        end

        def reference_attributes
          if reflection.polymorphic?
            [association_id_method, reflection.foreign_type]
          else
            [association_id_method]
          end
        end

        def error_property
          association_id_method
        end

        def association_id(record)
          record.send(association_id_method)
        end

        def saved_reference_untouched?(record)
          !record.new_record? && reference_attributes_unchanged?(record) && loaded_record_matches_foreign_key?(record)
        end

        # We compare with the database value because will_save_change_to_attribute? is always false
        # for virtual attributes, e.g. from ActiveType. Their attribute_in_database is nil, so a
        # virtual foreign key that is present always counts as changed.
        def reference_attributes_unchanged?(record)
          reference_attributes.all? do |attribute|
            record.attribute_in_database(attribute) == record.send(attribute)
          end
        end

        # A record can be assigned without changing the foreign key, e.g. an unsaved record while the key is nil.
        # On save, ActiveRecord saves a new belongs_to target and writes its id into the foreign key (by default;
        # only autosave: false turns this off). It also writes the id of a target that was saved separately in the
        # meantime. So the stored key is not the unchanged one we see here, and the assigned record must be validated.
        # We don't need to compare the type of a polymorphic association. When the type changes,
        # ActiveRecord considers the loaded record stale and loads it again.
        def loaded_record_matches_foreign_key?(record)
          loaded = record.association(property).target
          return true if loaded.nil?

          !loaded.new_record? && loaded[reflection.association_primary_key(loaded.class)] == association_id(record)
        end

        def has_previously_saved_value?(record)
          !record.new_record?
        end

        # The record the foreign key points to in the database. It keeps a record's current value listed as
        # assignable even if it is no longer allowed. We can't ask ActiveRecord for it: the association reader
        # follows the changed key, and association.klass uses the current polymorphic type. So we read the saved
        # key and type with attribute_in_database. Custom primary keys need association_primary_key.
        def previously_saved_value(record)
          old_id = record.attribute_in_database(association_id_method)
          return if old_id.blank?
          return current_value(record) if reference_attributes_unchanged?(record) # No query if nothing changed.

          old_class = previously_saved_class(record)
          old_class&.find_by(reflection.association_primary_key(old_class) => old_id)
        end

        # A polymorphic association needs the saved type to find the class.
        def previously_saved_class(record)
          if reflection.polymorphic?
            old_type = record.attribute_in_database(reflection.foreign_type)
            record.class.polymorphic_class_for(old_type) if old_type.present?
          else
            reflection.klass
          end
        end

      end
    end
  end
end
