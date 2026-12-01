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
          # Values are only validated when they change. This also keeps a saved reference valid
          # while it points to a record that was deleted or is now hidden by a scope.
          return if unchanged_saved_reference?(record)

          value = current_value(record)
          valid = if blank_reference?(record, value)
            allow_blank?(record) || included_in_assignable_values?(record, nil)
          elsif dangling_reference?(record, value)
            # Like any other validation with a delegate, skip this one when the delegate is unavailable.
            # This raises DelegateUnavailable in that case.
            available_delegate(record) if delegate?
            false
          else
            included_in_assignable_values?(record, value)
          end

          unless valid
            record.errors.add(error_property, not_included_error_message)
          end
        rescue DelegateUnavailable
          # if the delegate is unavailable, the validation is skipped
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

        # Override point: Is this a saved reference that was not touched, so it needs no validation?
        def unchanged_saved_reference?(record)
          !record.new_record? && reference_unchanged?(record) && !target_mismatch?(record)
        end

        # Override point: Do the foreign key (and type for polymorphic associations) equal their database values?
        # We compare with the database value because will_save_change_to_attribute? is always false
        # for virtual attributes, e.g. from ActiveType. Their attribute_in_database is nil, so a
        # virtual foreign key that is present always counts as changed.
        def reference_unchanged?(record)
          reference_attributes.all? do |attribute|
            record.attribute_in_database(attribute) == record.send(attribute)
          end
        end

        # Override point: Does the loaded record not match the foreign key (an unsaved record, or another primary key)?
        # A record can be assigned without changing the foreign key, e.g. an unsaved record when
        # the foreign key is blank. That record would be saved together with the record, or it may
        # have been saved separately in the meantime. Either way it must be validated.
        def target_mismatch?(record)
          target = record.association(property).target
          return false unless target

          # We don't need to compare the type of a polymorphic association. When the type changes,
          # ActiveRecord considers the loaded record stale and loads it again.
          target.new_record? || target[reflection.association_primary_key(target.class)] != association_id(record)
        end

        # Override point: Is the foreign key blank, with no record assigned?
        # The type of a polymorphic association does not count.
        def blank_reference?(record, value)
          value.nil? && association_id(record).blank?
        end

        # Override point: Is the foreign key set, but the association loads no record?
        # This happens when the record does not exist, or is hidden by a default_scope of the
        # associated model or by a scope on the belongs_to association.
        def dangling_reference?(record, value)
          value.nil? && association_id(record).present?
        end

        def has_previously_saved_value?(record)
          !record.new_record?
        end

        def previously_saved_value(record)
          old_id = record.attribute_in_database(association_id_method)
          if old_id.present?
            if reference_unchanged?(record)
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
