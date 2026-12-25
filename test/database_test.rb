module Ginseng
  module Postgres
    class DatabaseTest < Test::Unit::TestCase
      def setup
        @db = Database.instance
      end

      def test_connection
        assert_kind_of(Sequel::Database, @db.connection)
      end

      def test_convert_infinite_timestamps
        assert_equal(:nil, @db.connection.convert_infinite_timestamps)
      end

      def test_escape_string
        assert_equal('あえ', @db.escape_string('あえ'))
        assert_equal(%(あえ"), @db.escape_string(%(あえ")))
        assert_equal(%(あえ''), @db.escape_string(%(あえ')))
      end

      def test_execute
        assert_predicate(@db.execute('tables', {schema: 'information_schema'}), :present?)
        @db.execute('tables', {schema: 'information_schema'}).each do |row|
          assert_kind_of(Hash, row)
        end
      end

      def test_execute_logs_elapsed_seconds
        original = @db.instance_variable_get(:@logger)
        logs = []
        logger = Object.new
        logger.define_singleton_method(:info) {|row| logs.push(row)}
        @db.instance_variable_set(:@logger, logger)
        # 壁時計が巻き戻っても、所要時間は負にならない
        clock = Time.now
        Time.singleton_class.alias_method(:original_now, :now)
        Time.define_singleton_method(:now) {clock -= 60}
        rows = @db.execute('tables', {schema: 'information_schema'})

        assert_equal(1, logs.count)
        assert_equal(rows.count, logs.first[:rows])
        assert_kind_of(Float, logs.first[:seconds])
        assert_operator(logs.first[:seconds], :>=, 0)
      ensure
        if Time.singleton_class.method_defined?(:original_now)
          Time.singleton_class.alias_method(:now, :original_now)
          Time.singleton_class.remove_method(:original_now)
        end
        @db.instance_variable_set(:@logger, original)
      end
    end
  end
end
