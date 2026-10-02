class CreateMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :messages do |t|
      t.string :key, null: false
      t.string :title, null: false
      t.text :body
      t.string :author, null: false, default: "sample"
      t.timestamps
    end
    add_index :messages, :key, unique: true
  end
end
