/// 文件篮格式组排序：先让有共同目标格式的组相邻，簇内按
/// 70% 数量少优先 + 30% 常用度综合排序；数量相同再按常用度与格式名稳定排序。
class BasketGroupInput {
  const BasketGroupInput({
    required this.key,
    required this.label,
    required this.count,
    required this.exts,
    required this.targets,
  });

  final String key;
  final String label;
  final int count;

  /// 该组包含的扩展名（小写）。
  final Set<String> exts;

  /// 该组所有文件共同可用的目标格式（交集）；为空表示暂无共同目标。
  final Set<String> targets;
}

/// 常用度越小越常用；未列出的格式排在已列出格式之后。
const Map<String, int> formatCommonnessRank = {
  'pdf': 0,
  'docx': 1,
  'doc': 2,
  'pptx': 3,
  'ppt': 4,
  'xlsx': 5,
  'xls': 6,
  'jpg': 7,
  'jpeg': 8,
  'png': 9,
  'gif': 10,
  'webp': 11,
  'bmp': 12,
  'tif': 13,
  'tiff': 14,
  'mp4': 15,
  'mov': 16,
  'avi': 17,
  'mkv': 18,
  'webm': 19,
  'mp3': 20,
  'wav': 21,
  'flac': 22,
  'ogg': 23,
  'm4a': 24,
  'aac': 25,
  'txt': 26,
  'md': 27,
  'html': 28,
  'srt': 29,
  'vtt': 30,
  'ass': 31,
  'zip': 32,
  'rar': 33,
  '7z': 34,
};

const int _fallbackRank = 1000;

const double basketQuantityWeight = 0.7;
const double basketCommonnessWeight = 0.3;

/// 常用度越小越靠前；未列出的格式统一使用稳定兜底值。
int formatCommonnessRankOf(String format) =>
    formatCommonnessRank[format.toLowerCase()] ?? _fallbackRank;

double basketCompositeScore({
  required int count,
  required int rank,
  required int maxCount,
  required int maxRank,
}) {
  final quantity = maxCount <= 0 ? 0.0 : count / maxCount;
  final commonness = maxRank <= 0 ? 0.0 : rank / maxRank;
  return basketQuantityWeight * quantity + basketCommonnessWeight * commonness;
}

int _groupRank(BasketGroupInput group) {
  if (group.exts.isEmpty) return _fallbackRank;
  var best = _fallbackRank;
  for (final ext in group.exts) {
    final rank = formatCommonnessRankOf(ext);
    if (rank < best) best = rank;
  }
  return best;
}

/// 任务页目标格式组排序输入。
class TargetFormatGroupInput {
  const TargetFormatGroupInput({required this.format, required this.count});

  final String format;
  final int count;
}

/// 目标格式组排序：沿用文件篮 70% 数量少优先 + 30% 常用度综合评分，
/// 同分按常用度与格式名稳定排序；未知格式使用兜底常用度并参与同分排序。
/// 任务页的“组”本身即目标格式，无法映射文件篮的“共同目标邻接簇”，
/// 因此直接对每个目标格式组应用同一簇内评分规则。
List<TargetFormatGroupInput> orderTargetFormatGroups(
  List<TargetFormatGroupInput> input,
) {
  if (input.length <= 1) return List<TargetFormatGroupInput>.of(input);
  final maxCount = input.fold<int>(
    0,
    (max, g) => g.count > max ? g.count : max,
  );
  final maxRank = input.fold<int>(1, (max, g) {
    final rank = formatCommonnessRankOf(g.format);
    return rank > max ? rank : max;
  });
  final ordered = List<TargetFormatGroupInput>.of(input);
  ordered.sort((a, b) {
    final rankA = formatCommonnessRankOf(a.format);
    final rankB = formatCommonnessRankOf(b.format);
    final byScore = basketCompositeScore(
      count: a.count,
      rank: rankA,
      maxCount: maxCount,
      maxRank: maxRank,
    ).compareTo(
      basketCompositeScore(
        count: b.count,
        rank: rankB,
        maxCount: maxCount,
        maxRank: maxRank,
      ),
    );
    if (byScore != 0) return byScore;
    final byRank = rankA.compareTo(rankB);
    if (byRank != 0) return byRank;
    return a.format.compareTo(b.format);
  });
  return ordered;
}

List<BasketGroupInput> orderBasketGroups(List<BasketGroupInput> input) {
  final valid = <BasketGroupInput>[];
  final invalid = <BasketGroupInput>[];
  for (final group in input) {
    if (group.key == 'invalid') {
      invalid.add(group);
    } else {
      valid.add(group);
    }
  }

  final maxCount = valid.fold<int>(
    0,
    (max, g) => g.count > max ? g.count : max,
  );
  final maxRank = valid.fold<int>(1, (max, g) {
    final rank = _groupRank(g);
    return rank > max ? rank : max;
  });

  int scoreCompare(BasketGroupInput a, BasketGroupInput b) {
    final scoreA = _score(a, maxCount, maxRank);
    final scoreB = _score(b, maxCount, maxRank);
    final byScore = scoreA.compareTo(scoreB);
    if (byScore != 0) return byScore;
    final byRank = _groupRank(a).compareTo(_groupRank(b));
    if (byRank != 0) return byRank;
    return a.label.compareTo(b.label);
  }

  // 目标格式有交集的组归入同一邻接簇；簇按簇内最优组排序。
  final clusters = <List<BasketGroupInput>>[];
  for (final group in valid) {
    List<BasketGroupInput>? hit;
    for (final cluster in clusters) {
      final shares = cluster.any(
        (other) => other.targets.intersection(group.targets).isNotEmpty,
      );
      if (shares) {
        hit = cluster;
        break;
      }
    }
    if (hit == null) {
      clusters.add([group]);
    } else {
      hit.add(group);
    }
  }

  for (final cluster in clusters) {
    cluster.sort(scoreCompare);
  }
  clusters.sort((a, b) => scoreCompare(a.first, b.first));

  return [for (final cluster in clusters) ...cluster, ...invalid];
}

double _score(BasketGroupInput group, int maxCount, int maxRank) {
  return basketCompositeScore(
    count: group.count,
    rank: _groupRank(group),
    maxCount: maxCount,
    maxRank: maxRank,
  );
}
