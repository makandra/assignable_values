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

        # Validation is based on the foreign key, because the association reader returns nil
        # for a foreign key that points to a record the association cannot load.
        def validate_record(record)
          # A saved reference is only validated again when it changes. So a reference to a record that
          # was deleted or is now hidden stays valid until someone changes it.
          return if saved_reference_untouched?(record)
          # Like all restrictions with a delegate, skip the validation when the delegate is blank.
          return if delegate? && delegate(record).blank?

          value = current_value(record)
          valid = if value
            # A record is assigned or loaded
            included_in_assignable_values?(record, value)
          elsif association_id(record).blank?
            # Nothing is referenced
            allow_blank?(record) || included_in_assignable_values?(record, nil)
          else
            # The foreign key points to a record the association cannot load, because it does not exist
            # or is hidden by a default_scope or by a scope on the belongs_to association
            false
          end

          unless valid
            record.errors.add(error_property, not_included_error_message)
          end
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

        # The record is saved, its foreign key (and type) are unchanged, and a loaded record, if any,
        # is the one the foreign key points to.
        def saved_reference_untouched?(record)
          !record.new_record? && foreign_key_unchanged?(record) && loaded_record_matches_foreign_key?(record)
        end

        # We compare with the database value because will_save_change_to_attribute? is always false
        # for virtual attributes, e.g. from ActiveType. Their attribute_in_database is nil, so a
        # virtual foreign key that is present always counts as changed.
        def foreign_key_unchanged?(record)
          reference_attributes.all? do |attribute|
            record.attribute_in_database(attribute) == record.send(attribute)
          end
        end

        # A record can be assigned without changing the foreign key, e.g. an unsaved record when the
        # foreign key is blank. It may also have been saved separately since. Either way it must be validated.
        # We don't need to compare the type of a polymorphic association: when the type changes,
        # ActiveRecord considers the loaded record stale and loads it again.
        def loaded_record_matches_foreign_key?(record)
          loaded = record.association(property).target
          loaded.nil? || (!loaded.new_record? && loaded[reflection.association_primary_key(loaded.class)] == association_id(record))
        end

        def has_previously_saved_value?(record)
          !record.new_record?
        end

        def previously_saved_value(record)
          old_id = record.attribute_in_database(association_id_method)
          if old_id.present?
            if foreign_key_unchanged?(record)
              current_value(record) # no need to query the database if nothing changed
            else
              old_class = if reflection.polymorphic?
                old_type = record.attribute_in_database(reflection.foreign_type)
                record.class.polymorphic_class_for(old_type) if old_type.present?
              else
                reflection.klass
              end
              old_class&.find_by(reflection.association_primary_key(old_class) => old_id)
            end
          end
        end

      end
    end
  end
end
