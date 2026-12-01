module AssignableValues
  module ActiveRecord
    module Restriction
      class BelongsToAssociation < Base

        def initialize(*)
          super
          if @options[:multiple]
            raise "Option :multiple is not allowed for restricting belongs_to associations."
          end
        end

        # Validation is based on the foreign key, because the association reader returns nil
        # for a foreign key that points to a record the association cannot load.
        def validate_record(record)
          # Values are only validated when they change. This also keeps a saved reference valid
          # while it points to a record that was deleted or is now hidden by a scope.
          return if unchanged_reference?(record)

          value = current_value(record)
          valid = if value
            included_in_assignable_values?(record, value)
          elsif association_id(record).present?
            # The foreign key points to a record that does not exist, or that is hidden by a
            # default_scope of the associated model or by a scope on the belongs_to association.
            available_delegate(record) if delegate?
            false
          else
            allow_blank?(record) || included_in_assignable_values?(record, nil)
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

        def unchanged_reference?(record)
          !record.new_record? && !reference_changed?(record) && !new_record_assigned?(record)
        end

        def reference_changed?(record)
          reference_attributes.any? { |attribute| record.will_save_change_to_attribute?(attribute) }
        end

        # An unsaved record can be assigned without changing a blank foreign key.
        # It would be saved together with the record, so it must be validated.
        def new_record_assigned?(record)
          target = record.association(property).target
          target && target.new_record?
        end

        def has_previously_saved_value?(record)
          !record.new_record?
        end

        def previously_saved_value(record)
          old_id = record.attribute_in_database(association_id_method)
          if old_id.present?
            if reference_changed?(record)
              old_class = if reflection.polymorphic?
                old_type = record.attribute_in_database(reflection.foreign_type)
                record.class.polymorphic_class_for(old_type) if old_type.present?
              else
                reflection.klass
              end
              old_class&.find_by(reflection.association_primary_key(old_class) => old_id)
            else
              current_value(record) # no need to query the database if nothing changed
            end
          end
        end

        def current_value(record)
          record.send(property)
        end

      end
    end
  end
end
