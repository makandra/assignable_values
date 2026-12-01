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
