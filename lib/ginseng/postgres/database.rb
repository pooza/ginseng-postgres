require 'sequel'
require 'pg'
require 'singleton'

module Ginseng
  module Postgres
    class Database
      include Singleton
      include Package

      attr_reader :connection

      def initialize
        @config = config_class.instance
        @logger = logger_class.new
        dsn = database_class.dsn
        raise DatabaseError, 'Invalid DSN' unless dsn.valid?
        @connection = Sequel.connect(
          dsn.to_s,
          max_connections: (@config['/postgres/pool/size'] rescue 4),
          pool_timeout: (@config['/postgres/pool/timeout'] rescue 5),
        )
        @connection.convert_infinite_timestamps = :nil
      rescue => e
        @logger.error(error: e)
        raise DatabaseError, e.message, e.backtrace
      end

      def escape_string(value)
        return PG::Connection.escape_string(value)
      end

      def create_sql(name, params = {})
        template = query_template_class.new(name)
        template.params = params
        return template.to_s
      rescue => e
        @logger.error(error: e, name: name, params: params)
        raise DatabaseError, e.message, e.backtrace
      end

      def execute(name, params = {})
        sql = nil
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        sql = create_sql(name, params)
        rows = @connection.fetch(sql).all.map(&:with_indifferent_access)
        secs = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
        @logger.info(sql: sql, rows: rows.count, seconds: secs.round(3)) if loggable? || slow?(secs)
        return rows
      rescue => e
        @logger.error(error: e, sql: sql)
        raise DatabaseError, e.message, e.backtrace
      end

      alias exec execute

      def loggable?
        return environment_class.test?
      end

      def slow?(seconds)
        return @config['/postgres/slow_query/seconds'] < seconds
      end

      def self.dsn
        return DSN.parse(Config.instance['/postgres/dsn'])
      rescue ConfigError
        return nil
      end

      def self.connect
        return instance
      end

      def self.config?
        return dsn.present?
      end
    end
  end
end
