systems = [
  'Advanced Dungeons & Dragons',
  'Call of Cthulhu',
  'Chainmail',
  'Conan',
  'Dungeons & Dragons',
  'Dungeons & Dragons 5ᵗʰ Edition',
  'Fate Core',
  'GURPS',
  'Middle-earth Role Playing',
  'Pathfinder',
  'Talisman'
]

editions = [
  'Advanced Dungeons & Dragons 1ˢᵗ Edition',
  'Advanced Dungeons & Dragons 2ⁿᵈ Edition',
  'Call of Cthulhu 6ᵗʰ Edition',
  'Call of Cthulhu 7ᵗʰ Edition',
  'Chainmail 3ʳᵈ Edition',
  'GURPS 3ʳᵈ Edition',
  'GURPS 4ᵗʰ Edition',
  'Middle-earth Role Playing 1ˢᵗ Edition',
  'Middle-earth Role Playing 2ⁿᵈ Edition',
  'Talisman 4ᵗʰ Edition'
]

ignored = [
  'Crossover',
  'Handout',
  'Original Dungeons & Dragons',
  'Pre-generated Characters',
  'Pre-generated Monsters',
  'Savage Worlds'
]

campaigns = [
  'Achtung! Cthulhu',
  'Al-Qadim',
  'Aquaria',
  'Blackmoor',
  'Dark Sun',
  'Dragonlance',
  'Dust',
  'Forgotten Realms',
  'Godlike',
  'Greyhawk',
  'Hyborian Age',
  'Inner Sea',
  'Interface Zero',
  'Kara-Tur',
  'Lankhmar',
  'Masque of the Red Death',
  'Maztica',
  'Mystara',
  'Planescape',
  'Ravenloft',
  'Spelljammer',
  'Thunder Rift'
]

types = [
  'Accessory',
  'Adventure',
  'Boxed Set',
  'Campaign Setting',
  'Character Sheet',
  'Crossover',
  'Handout',
  'Map',
  'Pre-generated Characters',
  'Pre-generated Monsters',
  'Rulebook',
  'Rules Supplement'
]

# Tags are singular for matching; paths use plurals.
type_plurals = {
  'Accessory'         => 'Accessories',
  'Adventure'         => 'Adventures',
  'Boxed Set'         => 'Boxed Sets',
  'Campaign Setting'  => 'Campaign Settings',
  'Character Sheet'   => 'Character Sheets',
  'Crossover'         => 'Crossovers',
  'Handout'           => 'Handouts',
  'Map'               => 'Maps',
  'Rulebook'          => 'Rulebooks',
  'Rules Supplement'  => 'Rules Supplements'
}

# Child -> parents within a category. When both child and any of its parents
# appear in a book's tags, the parents are dropped because the child is the
# more specific tag (or the one that should win).
system_parents = {
  'Advanced Dungeons & Dragons'    => ['Dungeons & Dragons'],
  'Dungeons & Dragons 5ᵗʰ Edition' => ['Dungeons & Dragons']
}

type_parents = {
  'Adventure' => ['Accessory', 'Map'],
  'Map'       => ['Accessory']
}

campaign_parents = {
  'Achtung! Cthulhu'        => ['Dust', 'Godlike', 'Interface Zero'],
  'Al-Qadim'                => ['Forgotten Realms'],
  'Aquaria'                 => ['Greyhawk'],
  'Blackmoor'               => ['Mystara', 'Greyhawk'],
  'Kara-Tur'                => ['Forgotten Realms'],
  'Masque of the Red Death' => ['Ravenloft'],
  'Maztica'                 => ['Forgotten Realms'],
  'Spelljammer'             => ['Dragonlance', 'Forgotten Realms', 'Greyhawk']
}

# Tags that, if present in a category, win over every other tag in that
# same category. Use sparingly: prefer parent_maps for local rules.
winners = {
  'campaign' => ['Ravenloft'],
  'type'     => ['Boxed Set']
}

# The above are tags, but categorized.
# Construct paths: system/edition/campaign/type
# Tags in `ignored` are stripped before processing and never become path elements.
# Multi-system, multi-campaign and multi-type books drop parents whose children are also tagged.
# Unmatched tags are warned in yellow.
# Other unresolved category collisions are warned in blue; we pick the first.
#
# Input: stdin, from
#   calibredb --with-library=~/Library/Calibre/rpgs.calibre list -f title,tags -w 1000
#
# For each book the constructed path is prefixed with 'Export/' and
# `calibredb export` is invoked to copy the book file there.
# The script aborts on the first export failure.

LIBRARY = 'http://localhost:8080/#rpgs.calibre'

YELLOW = "\e[33m"
BLUE   = "\e[34m"
RESET  = "\e[0m"

categories = {
  'system'   => systems,
  'edition'  => editions,
  'campaign' => campaigns,
  'type'     => types
}

known = categories.values.flatten

parent_maps = {
  'system'   => system_parents,
  'campaign' => campaign_parents,
  'type'     => type_parents
}

header = $stdin.readline
title_start = header.index('title')
tags_start  = header.index('tags')

$stdin.each_line do |line|
  next if line.strip.empty?

  id    = line[0...title_start].strip
  title = line[title_start...tags_start].strip
  tags  = line[tags_start..].strip.split(',').map(&:strip) - ignored

  (tags - known).each do |t|
    $stderr.puts "#{YELLOW}id #{id}: unmatched tag '#{t}'#{RESET}"
  end

  matches = categories.transform_values { |list| tags & list }

  winners.each do |cat, list|
    next if matches[cat].size <= 1
    winner = (matches[cat] & list).first
    matches[cat] = [winner] if winner
  end

  parent_maps.each do |cat, map|
    next if matches[cat].size <= 1
    parents = (matches[cat] & map.keys).flat_map { |c| map[c] }.uniq
    matches[cat] -= parents
  end

  picks = categories.keys.each_with_object({}) do |name, h|
    m = matches[name]
    if m.size > 1
      $stderr.puts "#{BLUE}id #{id}: multiple #{name} tags #{m.inspect}, picking '#{m.first}'#{RESET}"
    end
    h[name] = m.first
  end
  picks['type'] = type_plurals.fetch(picks['type'], picks['type']) if picks['type']

  # Path layout:
  #   no campaign:   system/edition/type
  #   has campaign:  system/edition/Campaign Settings/<campaign>/type
  # When type is itself 'Campaign Settings', drop it (the folder already
  # makes the kind clear).
  parts = [picks['system'], picks['edition']]
  if picks['campaign']
    parts << 'Campaign Settings' << picks['campaign']
    parts << picks['type'] unless picks['type'].nil? || picks['type'] == 'Campaign Settings'
  else
    parts << picks['type']
  end

  parts = [parts.first, 'Various'] if parts.include?('Various')

  target = (['Export'] + parts.compact).join('/')
  puts %{Exporting #{id} with title "#{title}" to #{target}}

  ok = system('calibredb', "--with-library=#{LIBRARY}", 'export',
              "--to-dir=#{target}",
              '--dont-write-opf', '--dont-save-cover', '--single-dir',
              '--template={title:re(:, -)}',
              id)
  unless ok
    $stderr.puts "Export failed for id #{id}"
    exit 1
  end
end
