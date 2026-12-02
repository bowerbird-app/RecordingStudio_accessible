# frozen_string_literal: true

module RecordingStudio
  module Services
    # Ancestor rows for many parents in one recursive query.
    # Each parent is a seed. A cycle or a walk past the depth cap marks
    # that seed and leaves its rows unused. Other seeds still return.
    class BatchAncestorRecords
      def self.load(parent_ids)
        new(parent_ids).load
      end

      def initialize(parent_ids)
        @parent_ids = Array(parent_ids).filter_map { |parent_id| parent_id.presence&.to_s }.uniq
        @recordings = RecordingStudio::Recording
      end

      def load
        return {} if parent_ids.empty?

        grouped = group_rows(@recordings.connection.select_all(sql))
        parent_ids.to_h { |parent_id| [parent_id, result_for(grouped[parent_id])] }
      end

      private

      attr_reader :parent_ids

      def result_for(rows)
        rows = Array(rows)
        return { recordings: [], walk_error: true } if rows.any? { |row| walk_error?(row) }

        { recordings: instantiate(rows), walk_error: false }
      end

      def instantiate(rows)
        columns = @recordings.column_names
        rows.map { |row| @recordings.instantiate(row.to_h.slice(*columns)) }
      end

      def group_rows(result)
        grouped = Hash.new { |hash, key| hash[key] = [] }
        result.each { |row| grouped[row.fetch("ancestor_seed_id").to_s] << row }
        grouped
      end

      def walk_error?(row)
        flagged?(row, "ancestor_cycle") || flagged?(row, "ancestor_depth_capped")
      end

      def flagged?(row, name)
        value = row[name]
        value == true || value.to_i == 1
      end

      def sql
        <<~SQL.squish
          WITH RECURSIVE ancestors AS (
            #{seed_sql}
            UNION ALL
            #{step_sql}
          )
          #{rows_sql}
        SQL
      end

      def seed_sql
        <<~SQL.squish
          SELECT recording.id, recording.parent_recording_id, 0 AS depth,
                 ARRAY[recording.id]::uuid[] AS path, 0 AS cycle, 0 AS depth_capped,
                 recording.id AS seed_id
          FROM #{table} recording
          WHERE recording.id IN (#{quoted_ids})
        SQL
      end

      def step_sql
        <<~SQL.squish
          SELECT parent.id, parent.parent_recording_id, ancestors.depth + 1,
                 ancestors.path || parent.id, #{cycle_flag}, #{depth_flag}, ancestors.seed_id
          FROM ancestors
          INNER JOIN #{table} parent ON parent.id = ancestors.parent_recording_id
          WHERE ancestors.parent_recording_id IS NOT NULL
            AND ancestors.cycle = 0 AND ancestors.depth_capped = 0
        SQL
      end

      def cycle_flag
        "CASE WHEN parent.id = ANY (ancestors.path) THEN 1 ELSE 0 END"
      end

      def depth_flag
        "CASE WHEN ancestors.depth + 1 >= #{depth_cap} THEN 1 ELSE 0 END"
      end

      def rows_sql
        <<~SQL.squish
          SELECT #{table}.*, ancestors.cycle AS ancestor_cycle,
                 ancestors.depth_capped AS ancestor_depth_capped,
                 ancestors.seed_id AS ancestor_seed_id
          FROM #{table}
          INNER JOIN ancestors ON ancestors.id = #{table}.id
          ORDER BY ancestors.seed_id, ancestors.depth ASC
        SQL
      end

      def table
        @recordings.quoted_table_name
      end

      def quoted_ids
        parent_ids.map { |parent_id| @recordings.connection.quote(parent_id) }.join(", ")
      end

      def depth_cap
        RecordingStudio::Tree::MAX_WALK_DEPTH.to_i
      end
    end
  end
end
