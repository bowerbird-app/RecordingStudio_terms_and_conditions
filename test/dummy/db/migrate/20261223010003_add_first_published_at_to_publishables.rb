# frozen_string_literal: true

class AddFirstPublishedAtToPublishables < ActiveRecord::Migration[8.1]
  def change
    unless column_exists?(:recording_studio_publishable_publishables, :first_published_at)
      add_column :recording_studio_publishable_publishables, :first_published_at, :datetime
    end

    return if index_exists?(:recording_studio_publishable_publishables, :first_published_at,
                            name: "index_rs_publishables_on_first_published_at")

    add_index :recording_studio_publishable_publishables, :first_published_at,
              name: "index_rs_publishables_on_first_published_at"
  end
end
