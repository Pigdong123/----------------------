package com.campus.convert.domain.dto;

import lombok.AllArgsConstructor;
import lombok.Data;

@Data
@AllArgsConstructor
public class FormatPreferenceResponse {
    private boolean jpgJpeg;
    private boolean docDocx;
    private boolean pptPptx;
    private boolean tifTiff;
}
