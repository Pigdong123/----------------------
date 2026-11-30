package com.campus.convert.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.campus.convert.domain.entity.GuestSession;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

import java.time.LocalDateTime;
import java.util.List;

@Mapper
public interface GuestSessionMapper extends BaseMapper<GuestSession> {

    @Select("SELECT * FROM guest_session WHERE token_id = #{tokenId} LIMIT 1")
    GuestSession selectByTokenId(@Param("tokenId") String tokenId);

    @Select("SELECT * FROM guest_session WHERE status = 'PENDING_DELETE' " +
            "AND pending_delete_at IS NOT NULL AND pending_delete_at <= #{before}")
    List<GuestSession> selectPendingBefore(@Param("before") LocalDateTime before);

    @Select("SELECT * FROM guest_session WHERE status IN ('ACTIVE','PENDING_DELETE')")
    List<GuestSession> selectAliveSessions();
}
