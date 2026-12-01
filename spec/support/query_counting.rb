module QueryCounting

  def sql_queries
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe('sql.active_record') do |*, payload|
      queries << payload[:sql] unless ['SCHEMA', 'TRANSACTION'].include?(payload[:name])
    end
    yield
    queries
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def instantiated_class_names
    class_names = []
    subscriber = ActiveSupport::Notifications.subscribe('instantiation.active_record') do |*, payload|
      class_names << payload[:class_name]
    end
    yield
    class_names
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

end

RSpec.configure do |config|
  config.include QueryCounting
end
